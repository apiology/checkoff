# frozen_string_literal: true

require_relative 'test_helper'
require_relative 'class_test'
require 'checkoff/task_selectors'

# rubocop:disable-next Metrics/ClassLength
class TestTaskSelectors < ClassTest
  # Answers .now and .today for the Time and Date classes given to a
  # real Checkoff::Tasks, so tests can mock the current time or date.
  class Clock
    # @return [Time]
    def now = Time.now

    # @return [Date]
    def today = Date.today
  end

  typed_delegate :tasks, Checkoff::Tasks
  typed_delegate :timelines, Checkoff::Timelines
  typed_delegate :client, Asana::Client
  typed_delegate :time_class, Time
  typed_mock :clock, Clock

  typed_mock :custom_field, Hash
  typed_mock :task, Asana::Resources::Task
  typed_mock :custom_field_gid, String
  typed_mock :task_gid, String
  typed_mock :story, Asana::Resources::Story
  typed_mock :custom_field_value_gid_1, String

  # @return [void]
  def stub_custom_fields
    mocks[:custom_fields] = Checkoff::CustomFields.new(client:)
  end

  # @return [Class<Time>] Time, with .now answered by #clock
  def clock_time_class
    clock = self.clock
    Class.new(Time) { define_singleton_method(:now) { clock.now } }
  end

  # @return [Class<Date>] Date, with .today answered by #clock
  def clock_date_class
    clock = self.clock
    Class.new(Date) { define_singleton_method(:today) { clock.today } }
  end

  # @return [void]
  def stub_tasks
    clock.stubs(:now).returns(Time.now)
    clock.stubs(:today).returns(Date.today)
    mocks[:tasks] = Checkoff::Tasks.new(client:, time_class: clock_time_class, date_class: clock_date_class)
  end

  # @param name [String]
  # @param value [Object]
  # @return [void]
  def stub_custom_field_value(name, value)
    custom_field.expects(:fetch).with('name').returns(name)
    custom_field.expects(:[]).with('display_value').returns(value)
  end

  # @param minutes [Integer, Float, String, NilClass]
  # @return [void]
  def stub_estimated_time(minutes)
    task.expects(:custom_fields).returns([{ 'name' => 'Estimated time',
                                            'number_value' => minutes }]).at_least(1)
  end

  # @return [void]
  def test_filter_via_custom_field_gid_values_gids_no_enum_value
    custom_field_gid = '123'
    enum_value_gid = '456'
    custom_field = {
      'gid' => custom_field_gid,
      'enum_value' => nil,
      'resource_type' => 'custom_field',
      'resource_subtype' => 'enum',
    }
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      custom_fields = [custom_field]
      task.expects(:custom_fields).returns(custom_fields)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   ['custom_field_gid_value_contains_any_gid?',
                                                    custom_field_gid,
                                                    [enum_value_gid]]))
  end

  # @return [void]
  def test_filter_via_custom_field_gid_values_gids_no_enum_value_multi_enum
    custom_field_gid = '123'
    enum_value_gid = '456'
    custom_field = {
      'gid' => custom_field_gid,
      'multi_enum_values' => [],
      'resource_type' => 'custom_field',
      'resource_subtype' => 'multi_enum',
    }
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      custom_fields = [custom_field]
      task.expects(:custom_fields).returns(custom_fields)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   ['custom_field_gid_value_contains_any_gid?',
                                                    custom_field_gid,
                                                    [enum_value_gid]]))
  end

  # @return [void]
  def test_filter_via_custom_field_gid_values_gids_no_enum_value_new_type
    custom_field_gid = '123'
    enum_value_gid = '456'
    custom_field = {
      'gid' => custom_field_gid,
      'multi_enum_values' => [],
      'resource_type' => 'custom_field',
      'resource_subtype' => 'something_unknown',
    }
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      custom_fields = [custom_field]
      task.expects(:custom_fields).returns(custom_fields).at_least(1)
      task.expects(:gid).returns(123)
    end
    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              ['custom_field_gid_value_contains_any_gid?',
                                               custom_field_gid,
                                               [enum_value_gid]])
    end

    assert_match(/Teach me how to handle resource_subtype something_unknown/, e.message)
  end

  # not sure why this would be the case, so set an alarm so I can understand
  #
  # @return [void]
  def test_filter_via_custom_field_custom_field_not_enabled
    custom_field_gid = '123'
    enum_value_gid = '456'
    custom_field = {
      'gid' => custom_field_gid,
      'enum_value' => {
        'gid' => enum_value_gid,
        'enabled' => false,
      },
      'resource_type' => 'custom_field',
      'resource_subtype' => 'enum',
    }
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      task.expects(:custom_fields).returns([custom_field])
    end
    # should not raise
    result = task_selectors.filter_via_task_selector(task,
                                                     ['custom_field_gid_value_contains_any_gid?',
                                                      custom_field_gid,
                                                      [enum_value_gid]])

    assert(result)
  end

  # @return [void]
  def test_filter_via_custom_field_none_matched
    custom_field_gid = '123'
    enum_value_gid = '456'
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      task.expects(:custom_fields).returns([]).at_least(1)
      task.expects(:gid).returns(123).at_least(1)
    end
    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              ['custom_field_gid_value_contains_any_gid?',
                                               custom_field_gid,
                                               [enum_value_gid]])
    end

    assert_match(/custom field with gid/, e.message)
  end

  # @return [void]
  def test_filter_via_custom_field_gid_values_gids_custom_field_not_provided
    custom_field_gid = '123'
    enum_value_gid = '456'
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      task.expects(:custom_fields).returns(nil).at_least(1)
      task.expects(:gid).returns(123)
    end
    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              ['custom_field_gid_value_contains_any_gid?',
                                               custom_field_gid,
                                               [enum_value_gid]])
    end

    assert_match(/extra_fields/, e.message)
  end

  # @return [void]
  def test_filter_via_custom_field_gid_values_gids
    custom_field_gid = '123'
    enum_value_gid = '456'
    custom_field = {
      'gid' => custom_field_gid,
      'enum_value' => {
        'gid' => enum_value_gid,
        'enabled' => true,
      },
      'resource_type' => 'custom_field',
      'resource_subtype' => 'enum',
    }
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      custom_fields = [custom_field]
      task.expects(:custom_fields).returns(custom_fields)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   ['custom_field_gid_value_contains_any_gid?',
                                                    custom_field_gid,
                                                    [enum_value_gid]]))
  end

  # @return [void]
  def test_filter_via_invalid_syntax
    task_selectors = get_test_object(Checkoff::TaskSelectors)
    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              [:bad_predicate?, [:custom_field_value,
                                                                 'custom_field_name']])
    end

    assert_match(/Syntax issue/, e.message)
  end

  # @return [void]
  def test_filter_via_custom_field_value_nil_false_found
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      custom_fields = [custom_field]
      stub_custom_field_value('custom_field_name', 'some value')
      task.expects(:custom_fields).returns(custom_fields)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:nil?, [:custom_field_value,
                                                            'custom_field_name']]))
  end

  # @return [void]
  def test_filter_via_custom_field_value_non_string_display_value
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      stub_custom_field_value('custom_field_name', 123)
      task.expects(:custom_fields).returns([custom_field])
    end

    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              [:nil?, [:custom_field_value,
                                                       'custom_field_name']])
    end
    assert_match(/Expected display_value to be a String or nil, got Integer/, e.message)
  end

  # @return [void]
  def mock_filter_via_custom_field_gid_value_gid_nil
    custom_fields = [custom_field]
    custom_field.expects(:fetch).with('gid').returns(custom_field_gid)
    task.expects(:custom_fields).returns(custom_fields)
    custom_field.expects(:[]).with('display_value').returns(nil)
  end

  # @return [void]
  def test_filter_via_custom_field_gid_value_gid_nil
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      mock_filter_via_custom_field_gid_value_gid_nil
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:nil?, [:custom_field_gid_value,
                                                            custom_field_gid]]))
  end

  # @return [void]
  def mock_filter_via_custom_field_gid_value_gid_present
    custom_fields = [custom_field]
    custom_field.expects(:fetch).with('gid').returns(custom_field_gid)
    task.expects(:custom_fields).returns(custom_fields)
    custom_field.expects(:[]).with('display_value').returns('some value')
  end

  # @return [void]
  def test_filter_via_custom_field_gid_value_gid_present
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      mock_filter_via_custom_field_gid_value_gid_present
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:nil?, [:custom_field_gid_value,
                                                            custom_field_gid]]))
  end

  # @return [void]
  def mock_filter_via_custom_field_gid_value_not_string
    stub_custom_fields
    custom_field.expects(:fetch).with('gid').returns(custom_field_gid)
    task.expects(:custom_fields).returns([custom_field])
    custom_field.expects(:[]).with('display_value').returns(123)
  end

  # @return [void]
  def test_filter_via_custom_field_gid_value_not_string
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      mock_filter_via_custom_field_gid_value_not_string
    end
    e = assert_raises(TypeError) do
      task_selectors.filter_via_task_selector(task,
                                              [:nil?, [:custom_field_gid_value,
                                                       custom_field_gid]])
    end

    assert_equal('Expected String display_value, got 123', e.message)
  end

  # @return [void]
  def test_filter_via_custom_field_value_custom_fields_not_provided
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      task.expects(:custom_fields).returns(nil)
    end
    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              [:nil?, [:custom_field_value,
                                                       'custom_field_name']])
    end

    assert_match(/extra_fields/, e.message)
  end

  # @return [void]
  def test_filter_via_custom_field_value_nil_none_found
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      custom_fields = []
      task.expects(:custom_fields).returns(custom_fields)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:nil?, [:custom_field_value,
                                                            'custom_field_name']]))
  end

  # @return [void]
  def test_filter_via_custom_field_value_gid_nil_none_found
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      custom_fields = []
      task.expects(:gid).returns('task_gid')
      task.expects(:custom_fields).returns(custom_fields)
    end
    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              [:nil?, [:custom_field_gid_value,
                                                       custom_field_gid]])
    end

    assert_match(/Could not find custom field with gid/, e.message)
  end

  # @return [void]
  def test_filter_via_task_selector_tag
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:tags).returns([])
    end

    refute(task_selectors.filter_via_task_selector(task, [:tag?, 'tag_name']))
  end

  # @return [void]
  def test_filter_via_task_selector_not
    task_selectors = get_test_object(Checkoff::TaskSelectors)

    refute(task_selectors.filter_via_task_selector(task, [:not, []]))
  end

  # @return [void]
  def test_filter_via_task_selector_and
    task_selectors = get_test_object(Checkoff::TaskSelectors)

    assert(task_selectors.filter_via_task_selector(task, [:and, [], []]))
  end

  # @return [void]
  def test_filter_via_task_selector_or
    task_selectors = get_test_object(Checkoff::TaskSelectors)

    assert(task_selectors.filter_via_task_selector(task, [:or, [], []]))
  end

  # @return [void]
  def test_filter_via_task_selector_simple
    task_selectors = get_test_object(Checkoff::TaskSelectors)

    assert(task_selectors.filter_via_task_selector(task, []))
  end

  # @return [void]
  def test_filter_via_task_selector_ready
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:task_ready?).with(task, period: :now_or_before, ignore_dependencies: false).returns(true)
    end

    assert(task_selectors.filter_via_task_selector(task, [:ready?]))
  end

  # @return [void]
  def expect_now_jan_1_2019
    clock.expects(:now).returns(Time.new(2019, 1, 1, 0, 0, 0, 0)).at_least(0)
  end

  # @return [void]
  def expect_starts_jan_1_2019_midnight
    task.expects(:start_at).returns('2019-01-01T00:00:00Z').at_least(1)
  end

  # @return [Mocha::Expectation]
  def expect_no_incomplete_dependencies
    tasks.expects(:incomplete_dependencies?).with(task).returns(false)
  end

  # @return [void]
  def mock_filter_via_task_selector_ready_between_relative_starts_no
    expect_tasks_not_mocked
    expect_now_jan_1_2019
    expect_starts_jan_1_2019_midnight
  end

  # @return [void]
  def test_filter_via_task_selector_ready_between_relative_starts_now
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      mock_filter_via_task_selector_ready_between_relative_starts_no
    end

    assert(task_selectors.filter_via_task_selector(task, [:in_period?, :ready, [:between_relative_days, nil, 2]]))
  end

  # @return [void]
  def mock_filter_via_task_selector_ready_between_relative_starts_today
    expect_now_jan_1_2019
    task.expects(:start_at).returns(nil)
    task.expects(:start_on).returns('2019-01-01').at_least(1)
  end

  # @return [void]
  def test_filter_via_task_selector_ready_between_relative_starts_today
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_tasks
      mock_filter_via_task_selector_ready_between_relative_starts_today
    end

    assert(task_selectors.filter_via_task_selector(task, [:in_period?, :ready, [:between_relative_days, nil, 2]]))
  end

  # @return [void]
  def mock_filter_via_task_selector_ready_between_relative_due_now
    expect_now_jan_1_2019
    task.expects(:start_at).returns(nil)
    task.expects(:start_on).returns(nil)
    task.expects(:due_at).returns('2019-01-01T00:00:00Z').at_least(1)
  end

  # @return [void]
  def test_filter_via_task_selector_ready_between_relative_due_now
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_tasks
      mock_filter_via_task_selector_ready_between_relative_due_now
    end

    assert(task_selectors.filter_via_task_selector(task, [:in_period?, :ready, [:between_relative_days, nil, 2]]))
  end

  # @return [void]
  def mock_due_on_jan_1_2019
    task.expects(:due_at).returns(nil).at_least(0)
    task.expects(:due_on).returns('2019-01-01').at_least(1)
  end

  # @return [void]
  def expect_no_start
    task.expects(:start_at).returns(nil)
    task.expects(:start_on).returns(nil)
  end

  # @return [void]
  def mock_filter_via_task_selector_ready_between_relative_due_today
    expect_tasks_not_mocked
    expect_now_jan_1_2019
    expect_no_start
    mock_due_on_jan_1_2019
  end

  # @return [void]
  def test_filter_via_task_selector_ready_between_relative_due_today
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      mock_filter_via_task_selector_ready_between_relative_due_today
    end

    assert(task_selectors.filter_via_task_selector(task, [:in_period?, :ready, [:between_relative_days, nil, 2]]))
  end

  # @return [void]
  def expect_no_due
    task.expects(:due_at).returns(nil).at_least(0)
    task.expects(:due_on).returns(nil).at_least(1)
  end

  # @return [void]
  def mock_filter_via_task_selector_ready_between_relative_no_due
    expect_now_jan_1_2019
    expect_no_start
    expect_no_due
  end

  # @return [void]
  def test_filter_via_task_selector_ready_between_relative_no_due
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_tasks
      mock_filter_via_task_selector_ready_between_relative_no_due
    end

    refute(task_selectors.filter_via_task_selector(task, [:in_period?, :ready, [:between_relative_days, nil, 2]]))
  end

  # @return [void]
  def expect_due_jan_1_2099
    task.expects(:due_at).returns(nil).at_least(1)
    task.expects(:due_on).returns('2099-01-01').at_least(1)
  end

  # @return [void]
  def mock_filter_via_task_selector_ready_between_relative_due_far_future
    expect_now_jan_1_2019
    expect_no_start
    expect_due_jan_1_2099
    expect_no_incomplete_dependencies.at_least(0)
  end

  # @return [void]
  def test_filter_via_task_selector_ready_between_relative_due_far_future
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      expect_tasks_not_mocked
      mock_filter_via_task_selector_ready_between_relative_due_far_future
    end

    refute(task_selectors.filter_via_task_selector(task, [:in_period?, :ready, [:between_relative_days, nil, 2]]))
  end

  # @return [void]
  def expect_incomplete_dependencies
    tasks.expects(:incomplete_dependencies?).with(task).returns(true)
  end

  # @return [void]
  def expect_tasks_not_mocked
    stub_tasks
  end

  # @return [void]
  def test_filter_via_task_selector_unassigned
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:assignee).returns(nil)
    end

    assert(task_selectors.filter_via_task_selector(task, [:unassigned?]))
  end

  # @return [void]
  def test_filter_via_custom_field_gid_value_contains_all_gids
    custom_field_gid = '123'
    enum_value_gid = '456'
    custom_field = {
      'gid' => custom_field_gid,
      'enum_value' => {
        'gid' => enum_value_gid,
        'enabled' => true,
      },
      'resource_type' => 'custom_field',
      'resource_subtype' => 'enum',
    }
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      custom_fields = [custom_field]
      task.expects(:custom_fields).returns(custom_fields)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   ['custom_field_gid_value_contains_all_gids?',
                                                    custom_field_gid,
                                                    [enum_value_gid]]))
  end

  # @return [void]
  def test_filter_via_task_selector_due_date_set
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      expect_no_due
    end

    refute(task_selectors.filter_via_task_selector(task, [:due_date_set?]))
  end

  # @return [void]
  def test_filter_via_task_selector_custom_field_less_than_n_days_from_now
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      expect_tasks_not_mocked
      clock.expects(:now).returns(Time.new(2000, 1, 1, 0, 0, 0, '+00:00')).at_least(1)
      task.expects(:custom_fields).returns([{ 'name' => 'start date',
                                              'display_value' => '2000-01-15' }]).at_least(1)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:in_period?, [:custom_field, 'start date'],
                                                    [:less_than_n_days_from_now, 90]]))
  end

  # @return [void]
  def test_filter_via_task_selector_custom_field_less_than_n_days_from_now_not_set
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      expect_tasks_not_mocked
      task.expects(:custom_fields).returns([{ 'name' => 'start date',
                                              'display_value' => nil }]).at_least(1)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:in_period?, [:custom_field, 'start date'],
                                                    [:less_than_n_days_from_now, 90]]))
  end

  # @return [void]
  def test_filter_via_task_selector_custom_field_less_than_n_days_from_now_custom_field_not_found
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      expect_tasks_not_mocked
      task.expects(:gid).returns('123')
      task.expects(:custom_fields).returns([{ 'name' => 'end date',
                                              'display_value' => '2000-01-15' }]).at_least(1)
    end

    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              [:in_period?, [:custom_field, 'start date'],
                                               [:less_than_n_days_from_now, 90]])
    end

    assert_match(/Could not find custom field with name start date in gid 123 with custom fields/,
                 e.message)
  end

  # @return [void]
  def test_filter_via_task_selector_custom_field_greater_than_or_equal_to_n_days_from_now
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      expect_tasks_not_mocked
      clock.expects(:now).returns(Time.new(2000, 1, 1, 0, 0, 0, '+00:00')).at_least(1)
      task.expects(:custom_fields).returns([{ 'name' => 'start date',
                                              'display_value' => '2000-01-15' }]).at_least(1)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:in_period?,
                                                    [:custom_field, 'start date'],
                                                    [:greater_than_or_equal_to_n_days_from_now,
                                                     90]]))
  end

  # @return [void]
  def test_filter_via_task_selector_custom_field_greater_than_or_equal_to_n_days_from_now_nil
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      expect_tasks_not_mocked
      task.expects(:custom_fields).returns([{ 'name' => 'start date',
                                              'display_value' => nil }]).at_least(1)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:in_period?, [:custom_field, 'start date'],
                                                    [:greater_than_or_equal_to_n_days_from_now, 90]]))
  end

  # @return [void]
  def test_filter_via_task_selector_custom_field_greater_than_or_equal_to_n_days_from_now_custom_field_not_found
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      expect_tasks_not_mocked
      stub_custom_fields
      task.expects(:gid).returns('123')
      task.expects(:custom_fields).returns([{ 'name' => 'end date',
                                              'display_value' => '2000-01-15' }]).at_least(1)
    end

    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              [:in_period?, [:custom_field, 'start date'],
                                               [:greater_than_or_equal_to_n_days_from_now, 90]])
    end

    assert_match(/Could not find custom field with name start date in gid 123 with custom fields/,
                 e.message)
  end

  # @return [void]
  def mock_filter_via_task_selector_modified_less_than_n_days_ago
    expect_tasks_not_mocked
    clock.expects(:now).returns(Time.new(2000, 1, 1, 0, 0, 0, '+00:00')).at_least(1)
    task.expects(:modified_at).returns(Time.new(1999, 12, 1, 0, 0, 0, '+00:00').to_s).at_least(1)
  end

  # @return [void]
  def test_filter_via_task_selector_modified_less_than_n_days_ago
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      mock_filter_via_task_selector_modified_less_than_n_days_ago
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:in_period?, :modified,
                                                    [:less_than_n_days_ago, 7]]))
  end

  # @return [void]
  def test_estimate_exceeds_duration_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      stub_estimated_time(960)
      task.expects(:start_on).returns('2000-01-01').at_least(1)
      task.expects(:due_on).returns('2000-01-01').at_least(1)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:estimate_exceeds_duration?]))
  end

  # @return [void]
  def test_estimate_exceeds_duration_false_no_estimate_set
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      stub_estimated_time(nil)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:estimate_exceeds_duration?]))
  end

  # @return [void]
  def test_estimate_exceeds_duration_true_only_due_set
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      stub_estimated_time(960)
      task.expects(:start_on).returns(nil).at_least(1)
      task.expects(:due_on).returns('2000-01-01').at_least(1)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:estimate_exceeds_duration?]))
  end

  # @return [void]
  def test_estimate_exceeds_duration_true_no_dates_set
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      stub_estimated_time(960)
      task.expects(:start_on).returns(nil).at_least(1)
      task.expects(:due_on).returns(nil).at_least(1)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:estimate_exceeds_duration?]))
  end

  # @return [void]
  def test_estimate_exceeds_duration_true_float_estimate
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      stub_estimated_time(480.5)
      task.expects(:start_on).returns('2000-01-01').at_least(1)
      task.expects(:due_on).returns('2000-01-01').at_least(1)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:estimate_exceeds_duration?]))
  end

  # @return [void]
  def test_estimate_exceeds_duration_raises_on_non_numeric_estimate
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      stub_estimated_time('960')
    end

    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task, [:estimate_exceeds_duration?])
    end
    assert_equal('Expected number_value to be an Integer or Float, got String', e.message)
  end

  # @return [void]
  def test_estimate_exceeds_duration_no_estimate_field
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      task.expects(:custom_fields).returns([]).at_least(1)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:estimate_exceeds_duration?]))
  end

  # @return [void]
  def test_filter_via_task_selector_modified_less_than_n_days_ago_nil
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      expect_tasks_not_mocked
      task.expects(:modified_at).returns(nil).at_least(1)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:in_period?, :modified,
                                                    [:less_than_n_days_ago, 7]]))
  end

  # @return [void]
  def test_filter_via_task_selector_modified_less_than_n_days_ago_field_not_supported
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      expect_tasks_not_mocked
    end

    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              [:in_period?, :bogus_at,
                                               [:less_than_n_days_ago, 7]])
    end

    assert_match(/Teach me how to handle field :bogus_at/, e.message)
  end

  # @return [void]
  def test_filter_via_task_selector_modified_less_than_n_days_ago_compound_field_not_supported
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      expect_tasks_not_mocked
    end

    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task,
                                              [:in_period?, [:bogus_compound_at],
                                               [:less_than_n_days_ago, 7]])
    end

    assert_match(/Teach me how to handle field \[:bogus_compound_at\]/, e.message)
  end

  # @return [void]
  def mock_filter_via_task_selector_field_greater_than_or_equal_to_n_days_from_today_due_on
    clock.expects(:today).returns(Date.new(2000, 1, 1)).at_least(1)
    task.expects(:due_at).returns(nil)
    task.expects(:due_on).returns(Date.new(2000, 1, 8).to_s).at_least(1)
  end

  # @return [void]
  def test_filter_via_task_selector_field_greater_than_or_equal_to_n_days_from_today_due_on
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      expect_tasks_not_mocked
      mock_filter_via_task_selector_field_greater_than_or_equal_to_n_days_from_today_due_on
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:in_period?, :due,
                                                    [:greater_than_or_equal_to_n_days_from_today, 7]]))
  end

  # @return [void]
  def mock_filter_via_task_selector_field_greater_than_or_equal_to_n_days_from_today_due_at
    expect_tasks_not_mocked
    clock.expects(:today).returns(Date.new(2000, 1, 1)).at_least(0)
    task.expects(:due_at).returns(Time.new(1999, 12, 1, 0, 0, 0, '+00:00').to_s).at_least(1)
  end

  # @return [void]
  def test_filter_via_task_selector_field_greater_than_or_equal_to_n_days_from_today_due_at
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      mock_filter_via_task_selector_field_greater_than_or_equal_to_n_days_from_today_due_at
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:in_period?, :due,
                                                    [:greater_than_or_equal_to_n_days_from_today, 7]]))
  end

  # @return [void]
  def mock_filter_via_task_selector_field_greater_than_or_equal_to_n_days_from_today_due_nil
    task.expects(:due_at).returns(nil).at_least(1)
    task.expects(:due_on).returns(nil).at_least(1)
  end

  # @return [void]
  def test_filter_via_task_selector_field_greater_than_or_equal_to_n_days_from_today_due_nil
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      expect_tasks_not_mocked
      mock_filter_via_task_selector_field_greater_than_or_equal_to_n_days_from_today_due_nil
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:in_period?, :due,
                                                    [:greater_than_or_equal_to_n_days_from_today, 7]]))
  end

  # @return [void]
  def test_filter_via_task_selector_custom_field_equal_to_date
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      task.expects(:custom_fields).returns([{ 'name' => 'end date',
                                              'display_value' => '2000-01-15' }]).at_least(1)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:equals?, [:custom_field_value, 'end date'], '2000-01-15']))
  end

  # @return [void]
  def test_filter_via_task_selector_custom_field_not_equal_to_date
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      task.expects(:custom_fields).returns([{ 'name' => 'end date',
                                              'display_value' => '2000-01-15' }]).at_least(1)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:equals?, [:custom_field_value, 'end date'], '2001-01-15']))
  end

  # @return [void]
  def test_filter_via_task_selector_last_story_created_less_than_n_days_ago_no_stories
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:stories).returns([])
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:last_story_created_less_than_n_days_ago?, 7, []]))
  end

  # @return [void]
  def mock_filter_via_task_selector_last_story_created_less_than_n_days_ago_ancient
    task.expects(:stories).returns([story])
    story.expects(:resource_subtype).returns('blah')
    time_class.expects(:now).returns(Time.new(2000, 1, 1, 0, 0, 0, '+00:00')).at_least(1)
    story.expects(:created_at).returns(Time.new(1950, 1, 1, 0, 0, 0, '+00:00').to_s)
  end

  # @return [void]
  def test_filter_via_task_selector_last_story_created_less_than_n_days_ago_ancient
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      mock_filter_via_task_selector_last_story_created_less_than_n_days_ago_ancient
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:last_story_created_less_than_n_days_ago?, 7, []]))
  end

  # @return [void]
  def mock_filter_via_task_selector_last_story_created_less_than_n_days_ago_recent
    task.expects(:stories).returns([story])
    story.expects(:resource_subtype).returns('blah')
    time_class.expects(:now).returns(Time.new(2000, 1, 1, 0, 0, 0, '+00:00')).at_least(1)
    story.expects(:created_at).returns(Time.new(1999, 12, 31, 0, 0, 0, '+00:00').to_s)
  end

  # @return [void]
  def test_filter_via_task_selector_last_story_created_less_than_n_days_ago_recent
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      mock_filter_via_task_selector_last_story_created_less_than_n_days_ago_recent
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:last_story_created_less_than_n_days_ago?, 7, []]))
  end

  # @return [void]
  def test_filter_via_task_selector_in_project_named_false
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:memberships).returns([])
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:in_project_named?, 'foo']))
  end

  # @return [void]
  def test_filter_via_task_selector_in_project_named_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:memberships).returns([{ 'project' => { 'name' => 'foo' } }])
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:in_project_named?, 'foo']))
  end

  # @return [void]
  def test_filter_via_task_selector_in_section_named_false
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:task_to_h).with(task).returns(
        'unwrapped' => { 'membership_by_section_name' => {} }
      )
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:in_section_named?, 'foo']))
  end

  # @return [void]
  def test_filter_via_task_selector_in_section_named_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:task_to_h).with(task).returns(
        'unwrapped' => { 'membership_by_section_name' => { 'foo' => {}, 'bar' => {} } }
      )
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:in_section_named?, 'foo']))
  end

  # @return [void]
  def test_dependent_on_previous_section_last_milestone
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      timelines
        .expects(:task_dependent_on_previous_section_last_milestone?)
        .with(task,
              limit_to_portfolio_gid: nil).returns(true)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:dependent_on_previous_section_last_milestone?]))
  end

  # @return [void]
  def test_in_portfolio_named_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:in_portfolio_named?).with(task, 'foo').returns(true)
    end

    assert(task_selectors.filter_via_task_selector(task,
                                                   [:in_portfolio_named?, 'foo']))
  end

  # @return [void]
  def test_in_portfolio_named_false
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:in_portfolio_named?).with(task, 'foo').returns(false)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:in_portfolio_named?, 'foo']))
  end

  # @return [void]
  def test_milestone_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:resource_subtype).returns('milestone')
    end

    assert(task_selectors.filter_via_task_selector(task, [:milestone?]))
  end

  # @return [void]
  def test_milestone_false
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:resource_subtype).returns('task')
    end

    refute(task_selectors.filter_via_task_selector(task, [:milestone?]))
  end

  # @return [void]
  def test_milestone_raises_without_resource_subtype
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:resource_subtype).returns(nil)
    end

    assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task, [:milestone?])
    end
  end

  # @return [void]
  def test_custom_field_gid_value_contains_any_gid_false_multi_enum
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      stub_custom_fields
      custom_fields = [
        {
          'gid' => custom_field_gid,
          'resource_subtype' => 'multi_enum',
          'multi_enum_values' => [],
        },
      ]
      task.expects(:custom_fields).returns(custom_fields)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:custom_field_gid_value_contains_any_gid?,
                                                    custom_field_gid, [custom_field_value_gid_1]]))
  end

  # @return [void]
  def test_last_task_milestone_does_not_depend_on_this_task
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      timelines.expects(:last_task_milestone_depends_on_this_task?).returns(true)
    end

    refute(task_selectors.filter_via_task_selector(task,
                                                   [:last_task_milestone_does_not_depend_on_this_task?]))
  end

  # @return [void]
  def test_in_a_real_project_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:task_to_h).with(task).returns(
        'unwrapped' => { 'membership_by_project_name' => { 'Real Project' => {} } }
      )
    end

    assert(task_selectors.filter_via_task_selector(task, [:in_a_real_project?]))
  end

  # @return [void]
  def test_in_a_real_project_false_only_my_tasks
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:task_to_h).with(task).returns(
        'unwrapped' => { 'membership_by_project_name' => { my_tasks: {} } }
      )
    end

    refute(task_selectors.filter_via_task_selector(task, [:in_a_real_project?]))
  end

  # @return [void]
  def test_section_name_starts_with_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:task_to_h).with(task).returns(
        'unwrapped' => { 'membership_by_section_name' => { 'Done items' => {} } }
      )
    end

    assert(task_selectors.filter_via_task_selector(task, [:section_name_starts_with?, 'Done']))
  end

  # @return [void]
  def test_section_name_starts_with_false
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:task_to_h).with(task).returns(
        'unwrapped' => { 'membership_by_section_name' => { 'Inbox' => {} } }
      )
    end

    refute(task_selectors.filter_via_task_selector(task, [:section_name_starts_with?, 'Done']))
  end

  # @return [void]
  def test_name_starts_with_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:name).returns('Done: ship it')
    end

    assert(task_selectors.filter_via_task_selector(task, [:name_starts_with?, 'Done']))
  end

  # @return [void]
  def test_name_starts_with_false
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:name).returns('Ship it')
    end

    refute(task_selectors.filter_via_task_selector(task, [:name_starts_with?, 'Done']))
  end

  # @return [void]
  def test_in_section_named_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:task_to_h).with(task).returns(
        'unwrapped' => { 'membership_by_section_name' => { 'Today' => {} } }
      )
    end

    assert(task_selectors.filter_via_task_selector(task, [:in_section_named?, 'Today']))
  end

  # @return [void]
  def test_in_section_named_false
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:task_to_h).with(task).returns(
        'unwrapped' => { 'membership_by_section_name' => { 'Today' => {} } }
      )
    end

    refute(task_selectors.filter_via_task_selector(task, [:in_section_named?, 'Tomorrow']))
  end

  # @return [void]
  def test_in_portfolio_more_than_once_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      tasks.expects(:in_portfolio_more_than_once?).with(task, 'portfolio').returns(true)
    end

    assert(task_selectors.filter_via_task_selector(task, [:in_portfolio_more_than_once?, 'portfolio']))
  end

  # @return [void]
  def test_no_milestone_depends_on_this_task_true
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      timelines.expects(:any_milestone_depends_on_this_task?)
        .with(task, limit_to_portfolio_name: nil).returns(false)
    end

    assert(task_selectors.filter_via_task_selector(task, [:no_milestone_depends_on_this_task?]))
  end

  # @return [void]
  def test_class_task_selector
    ARGV.replace([nil, nil, '["foo", []]'])

    assert_equal([:foo, []], Checkoff::TaskSelectors.task_selector)
  ensure
    ARGV.replace([$PROGRAM_NAME])
  end

  # @return [void]
  def test_class_task_selector_missing
    ARGV.replace([])

    e = assert_raises(RuntimeError) { Checkoff::TaskSelectors.task_selector }
    assert_match(/Please pass task_selector/, e.message)
  ensure
    ARGV.replace([$PROGRAM_NAME])
  end

  # @return [void]
  def test_validate_task_selector
    assert_equal(['foo', []], Checkoff::TaskSelectors.validate_task_selector(['foo', []]))
  end

  # @return [void]
  def test_validate_task_selector_not_array
    e = assert_raises(RuntimeError) { Checkoff::TaskSelectors.validate_task_selector('foo') }
    assert_match(/Expected a 2-element/, e.message)
  end

  # @return [void]
  def test_validate_task_selector_wrong_length
    e = assert_raises(RuntimeError) { Checkoff::TaskSelectors.validate_task_selector(['foo']) }
    assert_match(/Expected a 2-element/, e.message)
  end

  # @return [void]
  def test_validate_task_selector_function_name_not_string
    e = assert_raises(RuntimeError) { Checkoff::TaskSelectors.validate_task_selector([1, []]) }
    assert_match(/Expected function_name to be a String/, e.message)
  end

  # @return [void]
  def test_validate_task_selector_args_not_array
    e = assert_raises(RuntimeError) { Checkoff::TaskSelectors.validate_task_selector(['foo', 1]) }
    assert_match(/Expected args to be an Array/, e.message)
  end

  def respond_like_instance_of
    {
      config: Checkoff::Internal::EnvFallbackConfigLoader,
      workspaces: Checkoff::Workspaces,
      clients: Checkoff::Clients,
      client: Asana::Client,
      tasks: Checkoff::Tasks,
      timelines: Checkoff::Timelines,
      custom_fields: Checkoff::CustomFields,
    }
  end

  def respond_like
    {
      time_class: Time,
    }
  end

  # @return [void]
  def test_filter_via_task_selector_in_project_named_memberships_not_requested
    task_selectors = get_test_object(Checkoff::TaskSelectors) do
      task.expects(:memberships).returns(nil)
      task.expects(:gid).returns('123')
    end

    e = assert_raises(RuntimeError) do
      task_selectors.filter_via_task_selector(task, [:in_project_named?, 'foo'])
    end

    assert_match(/did you add 'memberships' in your extra_fields argument/, e.message)
  end
end
