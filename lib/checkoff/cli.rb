#!/usr/bin/env ruby
# typed: true

# frozen_string_literal: true

require 'json'
require 'ostruct'
require 'gli'
require 'cache_method'
require 'active_support'
require 'active_support/values/time_zone'
require_relative 'workspaces'
require_relative 'projects'
require_relative 'tasks'
require_relative 'sections'

module Checkoff
  # Move tasks from one place to another
  class MvSubcommand
    # @param from_workspace_arg [Symbol,String]
    # @param from_project_arg [Symbol,String]
    # @param from_section_arg [nil,String]
    # @return [void]
    def validate_and_assign_from_location(from_workspace_arg, from_project_arg, from_section_arg)
      if from_workspace_arg == :default_workspace
        # Figure out what to do here - we accept a default
        # workspace gid and default workspace_gid arguments elsewhere.
        # however, there are undefaulted workspace_name arguments as
        # well...
        raise NotImplementedError, 'Not implemented: Teach me how to look up default workspace name'
      end

      @from_workspace_name = from_workspace_arg
      @from_project_name = project_arg_to_name(from_project_arg)
      @from_section_name = from_section_arg
    end

    # @param to_project_arg [Symbol, String]
    #
    # @return [String, Symbol]
    def create_to_project_name(to_project_arg)
      if to_project_arg == :source_project
        from_project_name
      else
        project_arg_to_name(to_project_arg)
      end
    end

    # @param to_section_arg [Symbol, String, nil] :source_section
    #
    # @return [nil, String, Symbol]
    def create_to_section_name(to_section_arg)
      if to_section_arg == :source_section
        from_section_name
      else
        to_section_arg
      end
    end

    # @param to_workspace_arg [Symbol, String]
    # @param to_project_arg [Symbol, String]
    # @param to_section_arg [Symbol, String, nil] :source_section
    # @return [void]
    def validate_and_assign_to_location(to_workspace_arg, to_project_arg, to_section_arg)
      @to_workspace_name = to_workspace_arg
      @to_workspace_name = from_workspace_name if to_workspace_arg == :source_workspace
      @to_project_name = create_to_project_name(to_project_arg)
      @to_section_name = create_to_section_name(to_section_arg)

      return unless from_workspace_name != to_workspace_name

      raise NotImplementedError, 'Not implemented: Teach me how to move tasks between workspaces'
    end

    # @param from_workspace_arg [Symbol, String]
    # @param from_project_arg [Symbol, String]
    # @param from_section_arg [nil, String]
    # @param to_workspace_arg [Symbol, String]
    # @param to_project_arg [Symbol, String]
    # @param to_section_arg [Symbol, String, nil] :source_section
    # @param config [Checkoff::Internal::EnvFallbackConfigLoader, Hash]
    # @param projects [Checkoff::Projects]
    # @param sections [Checkoff::Sections]
    # @param logger [IO]
    # @return [void]
    def initialize(from_workspace_arg:,
                   from_project_arg:,
                   from_section_arg:,
                   to_workspace_arg:,
                   to_project_arg:,
                   to_section_arg:,
                   config: Checkoff::Internal::ConfigLoader.load(:asana),
                   projects: Checkoff::Projects.new(config:),
                   sections: Checkoff::Sections.new(config:),
                   logger: $stderr)
      validate_and_assign_from_location(from_workspace_arg, from_project_arg, from_section_arg)
      validate_and_assign_to_location(to_workspace_arg, to_project_arg, to_section_arg)

      @projects = projects
      @sections = sections
      @logger = logger
    end

    # @param tasks [Enumerable<Asana::Resources::Task>]
    # @param to_project [Asana::Resources::Project]
    # @param to_section [Asana::Resources::Section]
    # @return [void]
    def move_tasks(tasks, to_project, to_section)
      tasks.each do |task|
        # a. check if already in correct project and section (future)
        # b. if not, put it there
        @logger.puts "Moving #{task.name} to #{to_section.name}..."
        task.add_project(project: to_project.gid, section: to_section.gid)
      end
    end

    # @param from_workspace_name [String, Symbol]
    # @param from_project_name [String, Symbol]
    # @param from_section_name [String, Symbol, nil]
    # @return [Enumerable<Asana::Resources::Task>]
    def fetch_tasks(from_workspace_name, from_project_name, from_section_name)
      if from_section_name == :all_sections
        raise NotImplementedError, 'Not implemented: Teach me how to move all sections of a project'
      end

      sections.tasks(from_workspace_name, from_project_name, from_section_name)
    end

    # @return [void]
    def run
      # 0. Look up project and section gids
      to_project = projects.project_or_raise(to_workspace_name, to_project_name)
      to_section = sections.section_or_raise(to_workspace_name, to_project_name, to_section_name)

      # 1. Get list of tasks which match
      tasks = fetch_tasks(from_workspace_name, from_project_name, from_section_name)
      # 2. for each task,
      move_tasks(tasks, to_project, to_section)
      # 3. tell the user we're done'
      @logger.puts 'Done moving tasks'
    end

    private

    attr_reader :from_workspace_name, :from_project_name, :from_section_name,
                :to_workspace_name, :to_project_name, :to_section_name,
                :projects, :sections

    # @param project_arg [Symbol, String]
    # @return [Symbol, String]
    def project_arg_to_name(project_arg)
      arg = project_arg.to_s
      if arg.start_with?(':')
        arg.delete_prefix(':').to_sym
      else
        arg
      end
    end
  end

  # CLI subcommand that shows tasks in JSON form
  class ViewSubcommand
    # @param workspace_name [String]
    # @param project_name [String, Symbol]
    # @param section_name [String, Symbol, nil]
    # @param task_name [String, nil]
    # @param config [Checkoff::Internal::EnvFallbackConfigLoader, Hash]
    # @param projects [Checkoff::Projects]
    # @param sections [Checkoff::Sections]
    # @param tasks [Checkoff::Tasks]
    # @param stderr [IO]
    def initialize(workspace_name, project_name, section_name,
                   task_name,
                   config: Checkoff::Internal::ConfigLoader.load(:asana),
                   projects: Checkoff::Projects.new(config:),
                   sections: Checkoff::Sections.new(config:,
                                                    projects:),
                   tasks: Checkoff::Tasks.new(config:,
                                              sections:),
                   stderr: $stderr)
      @workspace_name = workspace_name
      @stderr = stderr
      validate_and_assign_project_name(project_name)
      @section_name = section_name
      @task_name = task_name
      @sections = sections
      @tasks = tasks
    end

    # @return [String]
    def run
      if section_name.nil?
        run_on_project(workspace_name, project_name)
      elsif task_name.nil?
        run_on_section(workspace_name, project_name, section_name)
      else
        run_on_task(workspace_name, project_name, section_name, task_name)
      end
    end

    private

    # @param project_name [String, Symbol]
    # @return [String, Symbol]
    def validate_and_assign_project_name(project_name)
      name = project_name.to_s
      @project_name = if name.start_with?(':')
                        name.delete_prefix(':').to_sym
                      else
                        name
                      end
    end

    # @param workspace [String, Symbol]
    # @param project [String, Symbol]
    #
    # @return [String]
    def run_on_project(workspace, project)
      tasks_by_section =
        sections.tasks_by_section(workspace, project)
      tasks_by_section.update(tasks_by_section) do |_key, tasks|
        tasks_to_hash(tasks)
      end
      tasks_by_section.to_json
    end

    # @param workspace [String, Symbol]
    # @param project [String, Symbol]
    # @param section [String, Symbol, nil]
    # @return [String]
    def run_on_section(workspace, project, section)
      section = nil if section == ''
      tasks = sections.tasks(workspace, project, section) || []
      tasks_to_hash(tasks).to_json
    end

    # @param workspace [String, Symbol]
    # @param project [String, Symbol]
    # @param section [String, Symbol, nil]
    # @param task_name [String]
    # @return [String]
    def run_on_task(workspace, project, section, task_name)
      section = nil if section == ''
      task = tasks.task(workspace.to_s, project, task_name, section_name: section)
      raise "Task not found: #{task_name}" if task.nil?

      task_to_hash(task).to_json
    end

    # @param task [Asana::Resources::Task]
    # @return [Hash{Symbol => undefined}]
    def task_to_hash(task)
      task_out = {
        name: task.name,
      }
      if task.due_on
        task_out[:due] = task.due_on
      elsif task.due_at
        task_out[:due] = task.due_at
      end
      task_out
    end

    # @param tasks [Enumerable<Asana::Resources::Task>]
    # @return [Array<Hash>]
    def tasks_to_hash(tasks)
      tasks.map { |task| task_to_hash(task) }
    end

    attr_reader :workspace_name, :project_name, :section_name, :task_name, :sections, :tasks, :stderr
  end

  # CLI subcommand that creates a task
  class QuickaddSubcommand
    # @param workspace_name [String]
    # @param task_name [String]
    # @param config [Internal::EnvFallbackConfigLoader, Hash]
    # @param workspaces [Checkoff::Workspaces]
    # @param tasks [Checkoff::Tasks]
    def initialize(workspace_name, task_name,
                   config: Checkoff::Internal::ConfigLoader.load(:asana),
                   workspaces: Checkoff::Workspaces.new(config:),
                   tasks: Checkoff::Tasks.new(config:))
      @workspace_name = workspace_name
      @task_name = task_name
      @workspaces = workspaces
      @tasks = tasks
    end

    # @return [void]
    def run
      workspace = @workspaces.workspace_or_raise(workspace_name)
      @tasks.add_task(task_name,
                      workspace_gid: workspace.gid)
    end

    private

    attr_reader :workspace_name, :task_name
  end

  # CLI subcommand that changes an existing task's due date or time
  # and/or marks it complete
  class UpdateSubcommand
    TIME_ZONE = 'America/New_York'

    # app.asana.com/1/<workspace>[/project/<project>]/task/<task> or
    # the older app.asana.com/0/<project>/<task>[/f]
    TASK_URL = %r{\Ahttps://app\.asana\.com/(?:0/\d+|1/\d+(?:/project/\d+)?/task)/(\d+)(?:/f)?/?(?:[?#].*)?\z}

    # @param task_args [Array<String>] workspace, project, section and
    #   task name as view takes them (section '' for the whole
    #   project), or with url, one Asana task URL
    # @param url [Boolean]
    # @param due_on [String, nil] today, tomorrow or YYYY-MM-DD
    # @param due_at [String, nil] a time such as 11:30am, on the
    #   due_on date if given, else today; or a full time such as
    #   2026-12-02T11:30:00-05:00.  Read in TIME_ZONE unless it
    #   gives an offset.
    # @param complete [Boolean]
    # @param config [Checkoff::Internal::EnvFallbackConfigLoader, Hash]
    # @param tasks [Checkoff::Tasks]
    # @param now [ActiveSupport::TimeWithZone] the current time in TIME_ZONE
    def initialize(task_args, url: false, due_on: nil, due_at: nil, complete: false,
                   config: Checkoff::Internal::ConfigLoader.load(:asana),
                   tasks: Checkoff::Tasks.new(config:),
                   now: zone.now)
      @task_args = task_args
      @url = url
      @due_on = due_on
      @due_at = due_at
      @complete = complete
      @tasks = tasks
      @now = now
    end

    # @return [void]
    def run
      changes = due_changes
      changes[:completed] = true if complete
      raise ArgumentError, 'Give --due_on, --due_at or --complete' if changes.empty?

      tasks.update_task(task_gid, **changes)
    end

    private

    # @return [String]
    def task_gid
      url ? gid_from_url : gid_from_names
    end

    # @return [String]
    def gid_from_names
      raise ArgumentError, 'Give workspace, project, section and task_name, or --url' unless task_args.length == 4

      workspace_name, project_arg, section_arg, task_name = task_args
      gid = tasks.gid_for_task(workspace_name, project_name(project_arg), section_name(section_arg), task_name)
      raise "Task not found: #{task_name}" if gid.nil?

      gid
    end

    # @return [String]
    def gid_from_url
      raise ArgumentError, 'Give exactly one Asana task URL with --url' unless task_args.length == 1

      task_url = task_args.fetch(0)
      task_url[TASK_URL, 1] || raise(ArgumentError, "Not an Asana task URL: #{task_url}")
    end

    # @param project_arg [String] a name, or e.g. :my_tasks
    # @return [String, Symbol]
    def project_name(project_arg)
      project_arg.start_with?(':') ? project_arg.delete_prefix(':').to_sym : project_arg
    end

    # @param section_arg [String] '' for the whole project
    # @return [String, nil]
    def section_name(section_arg)
      section_arg == '' ? nil : section_arg
    end

    # Asana rejects a request setting both due_on and due_at
    #
    # @return [Hash{Symbol => Date, ActiveSupport::TimeWithZone, Boolean}]
    def due_changes
      time = due_at_time
      return { due_at: time } if time

      date = due_on_date
      return { due_on: date } if date

      {}
    end

    # @return [ActiveSupport::TimeZone]
    def zone
      ActiveSupport::TimeZone[TIME_ZONE] || raise("Unknown time zone #{TIME_ZONE}")
    end

    # @return [Date, nil]
    def due_on_date
      date = due_on
      return nil if date.nil?

      case date
      when 'today' then now.to_date
      when 'tomorrow' then now.to_date + 1
      else Date.iso8601(date)
      end
    end

    # @return [ActiveSupport::TimeWithZone, nil]
    def due_at_time
      text = due_at
      return nil if text.nil?

      date = due_on_date
      # Date._parse fills a bare time's missing date from this
      base = date ? zone.local(date.year, date.month, date.day) : now
      time = zone.parse(text, base)
      raise ArgumentError, "Could not parse --due_at #{text}" unless time.is_a?(ActiveSupport::TimeWithZone)

      time
    end

    attr_reader :task_args, :url, :due_on, :due_at, :complete, :tasks, :now
  end

  # Builds the subcommands CheckoffGLIApp runs, giving the quickadd,
  # view and update subcommands the collaborators they accept out of those passed
  # here; the rest fall back to the subcommand's own defaults.
  class SubcommandFactory
    # @param mv_subcommand_class [Class<MvSubcommand>]
    # @param collaborators [Hash{Symbol => Object}]
    def initialize(mv_subcommand_class: MvSubcommand, **collaborators)
      @mv_subcommand_class = mv_subcommand_class
      @collaborators = collaborators
    end

    # @param workspace_name [String]
    # @param task_name [String]
    # @return [QuickaddSubcommand]
    def quickadd(workspace_name, task_name)
      QuickaddSubcommand.new(workspace_name, task_name,
                             **@collaborators.slice(:config, :workspaces, :tasks))
    end

    # @param workspace_name [String]
    # @param project_name [String]
    # @param section_name [String, nil]
    # @param task_name [String, nil]
    # @return [ViewSubcommand]
    def view(workspace_name, project_name, section_name, task_name)
      ViewSubcommand.new(workspace_name, project_name, section_name, task_name,
                         **@collaborators.slice(:config, :projects, :sections, :tasks, :stderr))
    end

    # @param task_args [Array<String>]
    # @param url [Boolean]
    # @param due_on [String, nil]
    # @param due_at [String, nil]
    # @param complete [Boolean]
    # @return [UpdateSubcommand]
    def update(task_args, url:, due_on:, due_at:, complete:)
      UpdateSubcommand.new(task_args, url:, due_on:, due_at:, complete:,
                                      **@collaborators.slice(:config, :tasks, :now))
    end

    # @param from_workspace_arg [Symbol, String]
    # @param from_project_arg [Symbol, String]
    # @param from_section_arg [nil, String]
    # @param to_workspace_arg [Symbol, String]
    # @param to_project_arg [Symbol, String]
    # @param to_section_arg [Symbol, String, nil]
    # @return [MvSubcommand]
    def mv(from_workspace_arg:, from_project_arg:, from_section_arg:,
           to_workspace_arg:, to_project_arg:, to_section_arg:)
      @mv_subcommand_class.new(from_workspace_arg:, from_project_arg:, from_section_arg:,
                               to_workspace_arg:, to_project_arg:, to_section_arg:)
    end
  end

  # Provide ability for CLI to pull Asana items
  class CheckoffGLIApp
    extend ::GLI::App

    class << self
      # @return [SubcommandFactory]
      def subcommand_factory
        @subcommand_factory ||= SubcommandFactory.new
      end

      # @return [SubcommandFactory, nil] nil restores the default
      attr_writer :subcommand_factory
    end

    program_desc 'Command-line client for Asana (unofficial)'

    subcommand_option_handling :normal
    arguments :strict

    desc 'Add a short task to Asana'
    arg 'workspace'
    arg 'task_name'
    # @param c [GLI::Command]
    command :quickadd do |c|
      # @param args [Array<String>]
      c.action do |_global_options, _options, args|
        workspace_name = args.fetch(0)
        task_name = args.fetch(1)

        subcommand_factory.quickadd(workspace_name, task_name).run
      end
    end

    desc 'Output representation of Asana tasks'
    arg 'workspace'
    arg 'project'
    arg 'section', :optional
    arg 'task_name', :optional
    # @param c [GLI::Command]
    command :view do |c|
      # @param args [Array<String>]
      c.action do |_global_options, _options, args|
        workspace_name = args.fetch(0)
        project_name = args.fetch(1)
        section_name = args[2]
        task_name = args[3]

        puts subcommand_factory.view(workspace_name, project_name, section_name, task_name).run
      end
    end

    desc 'Change the due date or time of a task, or mark it complete'
    arg 'workspace'
    arg 'project', :optional
    arg 'section', :optional
    arg 'task_name', :optional
    # @param c [GLI::Command]
    command :update do |c|
      c.switch :url, negatable: false, desc: 'Take one Asana task URL in place of the other arguments'
      c.flag :due_on,
             type: String,
             desc: 'New due date: today, tomorrow or YYYY-MM-DD'
      c.flag :due_at,
             type: String,
             desc: 'New due time in America/New_York, such as 11:30am ' \
                   '(on the --due_on date if given, else today), or a full ISO 8601 time'
      c.switch :complete,
               negatable: false,
               desc: 'Mark the task complete'
      # @param options [Hash]
      # @param args [Array<String>]
      c.action do |_global_options, options, args|
        subcommand_factory.update(args,
                                  url: options['url'],
                                  due_on: options['due_on'],
                                  due_at: options['due_at'],
                                  complete: options['complete']).run
      end
    end

    desc 'Move tasks from one section to another within a project'

    # rubocop:disable Metrics/BlockLength
    # @param c [GLI::Command]
    command :mv do |c|
      c.flag :from_workspace,
             type: String,
             default_value: :default_workspace,
             desc: 'Workspace to move tasks from'
      c.flag :from_project,
             type: String,
             required: true,
             desc: 'Project to move tasks from'
      c.flag :from_section,
             type: String,
             default_value: :all_sections,
             desc: 'Section to move tasks from'
      c.flag :to_workspace,
             type: String,
             default_value: :source_workspace,
             desc: 'Workspace to move tasks to'
      c.flag :to_project,
             type: String,
             default_value: :source_project,
             desc: 'Section to move tasks to'
      c.flag :to_section,
             type: String,
             default_value: :source_section,
             desc: 'Section to move tasks to'
      # @param options [Hash]
      c.action do |_global_options, options, _args|
        from_workspace = options.fetch('from_workspace')
        from_project = options.fetch('from_project')
        from_section = options.fetch('from_section')
        to_workspace = options.fetch('to_workspace')
        to_project = options.fetch('to_project')
        to_section = options.fetch('to_section')
        subcommand_factory.mv(from_workspace_arg: from_workspace,
                              from_project_arg: from_project,
                              from_section_arg: from_section,
                              to_workspace_arg: to_workspace,
                              to_project_arg: to_project,
                              to_section_arg: to_section).run
      end
    end
    # rubocop:enable Metrics/BlockLength
  end
end
