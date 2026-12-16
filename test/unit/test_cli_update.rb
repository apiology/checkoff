# typed: false
# frozen_string_literal: true

require 'checkoff/cli'
require_relative 'test_helper'

# Test the Checkoff::CLI class with update subcommand
class TestCLIUpdate < Minitest::Test
  typed_mock :config, Hash
  typed_mock :tasks, Checkoff::Tasks

  # @return [String]
  def task_gid
    '123'
  end

  # @return [ActiveSupport::TimeZone]
  def zone
    ActiveSupport::TimeZone['America/New_York'] || raise('Unknown time zone')
  end

  # 9pm ET, when UTC is already on the next day
  #
  # @return [ActiveSupport::TimeWithZone]
  def now
    zone.local(2026, 12, 2, 21, 0)
  end

  # @return [void]
  def teardown
    Checkoff::CheckoffGLIApp.subcommand_factory = nil
    super
  end

  # @param args [Array<String>]
  # @return [Integer]
  def run_cli(*args)
    Checkoff::CheckoffGLIApp.subcommand_factory =
      Checkoff::SubcommandFactory.new(config:, tasks:, now:)
    Checkoff::CheckoffGLIApp.run(['update', *args])
  end

  # @return [void]
  def test_due_at_time_today
    tasks.expects(:update_task).with(task_gid, due_at: zone.local(2026, 12, 2, 11, 30))

    assert_equal(0, run_cli('--due_at', '11:30am', task_gid))
  end

  # @return [void]
  def test_due_at_time_on_due_on_date
    tasks.expects(:update_task).with(task_gid, due_at: zone.local(2026, 12, 3, 11, 30))

    assert_equal(0, run_cli('--due_on', 'tomorrow', '--due_at', '11:30am', task_gid))
  end

  # @return [void]
  def test_due_at_iso_with_offset
    tasks.expects(:update_task).with(task_gid, due_at: zone.local(2026, 12, 5, 11, 30))

    assert_equal(0, run_cli('--due_at', '2026-12-05T11:30:00-05:00', task_gid))
  end

  # @return [void]
  def test_due_on_today
    tasks.expects(:update_task).with(task_gid, due_on: Date.new(2026, 12, 2))

    assert_equal(0, run_cli('--due_on', 'today', task_gid))
  end

  # @return [void]
  def test_due_on_tomorrow
    tasks.expects(:update_task).with(task_gid, due_on: Date.new(2026, 12, 3))

    assert_equal(0, run_cli('--due_on', 'tomorrow', task_gid))
  end

  # @return [void]
  def test_due_on_iso_date
    tasks.expects(:update_task).with(task_gid, due_on: Date.new(2027, 1, 4))

    assert_equal(0, run_cli('--due_on', '2027-01-04', task_gid))
  end

  # @return [void]
  def test_complete
    tasks.expects(:update_task).with(task_gid, completed: true)

    assert_equal(0, run_cli('--complete', task_gid))
  end

  # @return [void]
  def test_no_changes
    tasks.expects(:update_task).never

    refute_equal(0, run_cli(task_gid))
  end

  # @return [void]
  def test_unparseable_due_at
    tasks.expects(:update_task).never

    refute_equal(0, run_cli('--due_at', 'whenever', task_gid))
  end
end
