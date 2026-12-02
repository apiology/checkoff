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

  # @return [Array<String>]
  def task_names
    ['my workspace', 'my project', 'my section', 'my task']
  end

  # @return [void]
  def expect_task_found
    tasks.expects(:gid_for_task).with('my workspace', 'my project', 'my section', 'my task').returns(task_gid)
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
    expect_task_found
    tasks.expects(:update_task).with(task_gid, due_at: zone.local(2026, 12, 2, 11, 30))

    assert_equal(0, run_cli('--due_at', '11:30am', *task_names))
  end

  # @return [void]
  def test_due_at_time_on_due_on_date
    expect_task_found
    tasks.expects(:update_task).with(task_gid, due_at: zone.local(2026, 12, 3, 11, 30))

    assert_equal(0, run_cli('--due_on', 'tomorrow', '--due_at', '11:30am', *task_names))
  end

  # @return [void]
  def test_due_at_iso_with_offset
    expect_task_found
    tasks.expects(:update_task).with(task_gid, due_at: zone.local(2026, 12, 5, 11, 30))

    assert_equal(0, run_cli('--due_at', '2026-12-05T11:30:00-05:00', *task_names))
  end

  # @return [void]
  def test_due_on_today
    expect_task_found
    tasks.expects(:update_task).with(task_gid, due_on: Date.new(2026, 12, 2))

    assert_equal(0, run_cli('--due_on', 'today', *task_names))
  end

  # @return [void]
  def test_due_on_tomorrow
    expect_task_found
    tasks.expects(:update_task).with(task_gid, due_on: Date.new(2026, 12, 3))

    assert_equal(0, run_cli('--due_on', 'tomorrow', *task_names))
  end

  # @return [void]
  def test_due_on_iso_date
    expect_task_found
    tasks.expects(:update_task).with(task_gid, due_on: Date.new(2027, 1, 4))

    assert_equal(0, run_cli('--due_on', '2027-01-04', *task_names))
  end

  # @return [void]
  def test_complete
    expect_task_found
    tasks.expects(:update_task).with(task_gid, completed: true)

    assert_equal(0, run_cli('--complete', *task_names))
  end

  # @return [void]
  def test_no_changes
    tasks.expects(:update_task).never

    refute_equal(0, run_cli(*task_names))
  end

  # @return [void]
  def test_unparseable_due_at
    tasks.expects(:update_task).never

    refute_equal(0, run_cli('--due_at', 'whenever', *task_names))
  end

  # @return [void]
  def test_whole_project_and_my_tasks
    tasks.expects(:gid_for_task).with('my workspace', :my_tasks, nil, 'my task').returns(task_gid)
    tasks.expects(:update_task).with(task_gid, completed: true)

    assert_equal(0, run_cli('--complete', 'my workspace', ':my_tasks', '', 'my task'))
  end

  # @return [void]
  def test_task_not_found
    tasks.expects(:gid_for_task).returns(nil)
    tasks.expects(:update_task).never

    refute_equal(0, run_cli('--complete', *task_names))
  end

  # @return [void]
  def test_gid_without_url_rejected
    tasks.expects(:update_task).never

    refute_equal(0, run_cli('--complete', task_gid))
  end

  # @return [void]
  def test_url
    tasks.expects(:update_task).with('1209122155289706', completed: true)

    assert_equal(0, run_cli('--complete', '--url',
                            'https://app.asana.com/1/5490822957494/project/1107901397356088/task/1209122155289706'))
  end

  # @return [void]
  def test_older_url
    tasks.expects(:update_task).with('1209122155289706', completed: true)

    assert_equal(0, run_cli('--complete', '--url', 'https://app.asana.com/0/1107901397356088/1209122155289706/f'))
  end

  # @return [void]
  def test_url_not_a_task
    tasks.expects(:update_task).never

    refute_equal(0, run_cli('--complete', '--url', 'https://app.asana.com/1/5490822957494/project/1107901397356088'))
  end

  # @return [void]
  def test_url_with_names_rejected
    tasks.expects(:update_task).never

    refute_equal(0, run_cli('--complete', '--url', *task_names))
  end
end
