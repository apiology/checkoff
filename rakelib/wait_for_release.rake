# frozen_string_literal: true

require 'net/http'
require 'rubygems/remote_fetcher'

# Where this gem's releases go
GEM_SOURCE = URI('https://rubygems.org/')
RELEASE_WAIT_SECONDS = 600
RELEASE_POLL_SECONDS = 15

# The indexes a downstream build reads to find a release.  gem search
# reads latest_specs; Bundler reads versions, then info/<gem>.  Each is
# cached separately, so a release can show up in one minutes before
# another.
class ReleaseIndexes
  def initialize(name, version)
    @name = name
    @version = version
    @credentials = Bundler.settings.credentials_for(GEM_SOURCE)
    @bundler_uri = GEM_SOURCE.dup
    # Bundler reads rubygems.org's compact index from this host
    @bundler_uri.host = 'index.rubygems.org' if @bundler_uri.host == 'rubygems.org'
  end

  # @return [Array<String>] the indexes that don't list the version yet
  def missing
    {
      'gem search' => method(:gem_search?),
      'Bundler versions' => method(:bundler_versions?),
      "Bundler info/#{@name}" => method(:bundler_info?),
    }.reject { |_index, found| found.call }.keys
  end

  private

  def gem_search?
    gem_uri = GEM_SOURCE.dup
    gem_uri.userinfo = @credentials if @credentials
    Gem::Source.new(gem_uri).load_specs(:latest).any? do |tuple|
      tuple.name == @name && tuple.version.to_s == @version
    end
  end

  def bundler_versions?
    fetch('versions').each_line.any? do |line|
      gem_name, versions = line.split
      gem_name == @name && versions.split(',').include?(@version)
    end
  end

  def bundler_info?
    fetch("info/#{@name}").each_line.any? do |line|
      line.start_with?("#{@version} ", "#{@version}-")
    end
  end

  def fetch(path)
    uri = URI.join(@bundler_uri, path)
    request = Net::HTTP::Get.new(uri)
    request.basic_auth(*@credentials.split(':', 2)) if @credentials
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true) do |http|
      http.request(request)
    end
    response.value
    response.body
  end
end

desc 'Wait until downstream builds can see the released version'
task :wait_for_release, %i[version timeout] do |_task, args|
  spec = Gem::Specification.load(Dir['*.gemspec'].fetch(0))
  version = args.fetch(:version, spec.version.to_s)
  deadline = Time.now + Integer(args.fetch(:timeout, RELEASE_WAIT_SECONDS))
  indexes = ReleaseIndexes.new(spec.name, version)
  # Show each wait in the CI log as it happens
  $stdout.sync = true
  loop do
    missing = indexes.missing
    break if missing.empty?

    if Time.now > deadline
      abort "#{spec.name} #{version} still missing from " \
            "#{missing.join(', ')}; not triggering downstream builds"
    end
    puts "Waiting for #{spec.name} #{version} in #{missing.join(', ')}..."
    sleep RELEASE_POLL_SECONDS
  end
  puts "#{spec.name} #{version} is visible to gem search and Bundler"
end
