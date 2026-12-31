# frozen_string_literal: true

require_relative '../class_test'
require 'checkoff/internal/asana_event_filter'

class TestAsanaEventFilter < ClassTest
  typed_delegate :workspaces, Checkoff::Workspaces
  typed_delegate :client, Asana::Client
  typed_delegate :tasks, Checkoff::Tasks

  typed_mock :task, Asana::Resources::Task
  typed_mock :asana_tasks, Asana::ProxiedResourceClasses::Task

  # @return [void]
  def test_matches_nil_filters_true
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = nil
    end

    assert(asana_event_filter.matches?({}))
  end

  # @return [void]
  def test_matches_zero_filters_false
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = []
    end

    refute(asana_event_filter.matches?({}))
  end

  # @return [void]
  def test_matches_on_resource_type_true
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [{ 'resource_type' => 'task' }]
    end

    assert(asana_event_filter.matches?({ 'resource' => { 'resource_type' => 'task' } }))
  end

  # @return [void]
  def test_matches_on_resource_subtype_true
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [{ 'resource_subtype' => 'milestone' }]
    end

    assert(asana_event_filter.matches?({ 'resource' => { 'resource_subtype' => 'milestone' } }))
  end

  # @return [void]
  def test_matches_on_action_true
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [{ 'action' => 'deleted' }]
    end

    assert(asana_event_filter.matches?({ 'action' => 'deleted' }))
  end

  # @return [void]
  def test_matches_on_action_false
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [{ 'action' => 'deleted' }]
    end

    refute(asana_event_filter.matches?({ 'action' => 'completed' }))
  end

  TASK_NAME_CHANGED_EVENT = {
    'action' => 'changed',
    'created_at' => '2024-01-16T20:10:27.783Z',
    'change' => {
      'field' => 'name',
      'action' => 'changed',
    },
    'resource' => {
      'gid' => '456',
      'resource_type' => 'task',
      'resource_subtype' => 'default_task',
    },
    'user' => {
      'gid' => '123',
      'resource_type' => 'user',
    },
  }.freeze

  CUSTOM_FIELD_CHANGED_EVENT = {
    'action' => 'changed',
    'created_at' => '2023-11-23T18:00:00.271Z',
    'change' => {
      'field' => 'custom_fields',
      'action' => 'changed',
      'new_value' => {
        'gid' => '12',
        'resource_type' => 'custom_field',
        'resource_subtype' => 'enum',
        'enum_value' => {
          'gid' => '34',
          'resource_type' => 'enum_option',
        },
      },
    },
    'resource' => {
      'gid' => '56',
      'resource_type' => 'task',
      'resource_subtype' => 'default_task',
    },
    'user' => {
      'gid' => '78',
      'resource_type' => 'user',
    },
  }.freeze

  TASK_REMOVED_FROM_SECTION_EVENT = {
    'action' => 'removed',
    'created_at' => '2023-11-22T21:42:14.029Z',
    'parent' => {
      'gid' => '90',
      'resource_type' => 'section',
    },
    'resource' => {
      'gid' => '1',
      'resource_type' => 'task',
      'resource_subtype' => 'default_task',
    },
    'user' => {
      'gid' => '78',
      'resource_type' => 'user',
    },
  }.freeze

  TASK_COMPLETED_EVENT = {
    'user' => {
      'gid' => '123',
      'resource_type' => 'user',
    },
    'created_at' => '2024-01-13T20:51:41.806Z',
    'action' => 'changed',
    'resource' => {
      'gid' => '456',
      'resource_type' => 'task',
      'resource_subtype' => 'default_task',
    },
    'parent' => nil,
    'change' => { 'field' => 'completed', 'action' => 'changed' },
  }.freeze

  TASK_COMPLETED_EVENT_2 = {
    'user' => {
      'gid' => '123',
      'resource_type' => 'user',
    },
    'created_at' => '2024-01-15T12:34:45.332Z',
    'action' => 'changed',
    'resource' => {
      'gid' => '456',
      'resource_type' => 'task',
      'resource_subtype' => 'default_task',
    },
    'change' => {
      'field' => 'completed',
      'action' => 'changed',
    },
  }.freeze

  # @return [void]
  def test_fetched_section_gid
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [{ 'checkoff:fetched.section.gid' => '123' }]
      expect_task_fetched('456',
                          ['memberships.project.gid', 'memberships.project.name',
                           'memberships.section.name', 'assignee', 'assignee_section'],
                          task)
      task_data = {
        'unwrapped' => {
          'membership_by_section_gid' => {
            '123' => {},
          },
        },
      }
      tasks.expects(:task_to_h).with(task).returns(task_data)
    end

    assert(asana_event_filter.matches?(TASK_NAME_CHANGED_EVENT))
  end

  # What Asana returns for the fields checkoff:fetched.section.gid asks
  # for: assignee_section comes without its name
  FETCHED_TASK_DATA = {
    'gid' => '456',
    'memberships' => [
      {
        'project' => { 'gid' => '789', 'name' => 'Some project' },
        'section' => { 'gid' => '321', 'name' => 'Some section' },
      },
    ],
    'assignee' => { 'gid' => '123', 'resource_type' => 'user' },
    'assignee_section' => { 'gid' => '654', 'resource_type' => 'section' },
  }.freeze

  # @return [void]
  def test_fetched_section_gid_nameless_assignee_section
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [{ 'checkoff:fetched.section.gid' => '654' }]
      mocks[:tasks] = Checkoff::Tasks.new(client:)
      expect_task_fetched('456',
                          ['memberships.project.gid', 'memberships.project.name',
                           'memberships.section.name', 'assignee', 'assignee_section'],
                          task)
      expect_task_data(FETCHED_TASK_DATA)
    end

    assert(asana_event_filter.matches?(TASK_NAME_CHANGED_EVENT))
  end

  # @return [void]
  def test_matches_on_fields_true
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [{ 'fields' => ['custom_fields'] }]
    end

    assert(asana_event_filter.matches?(CUSTOM_FIELD_CHANGED_EVENT))
  end

  # @return [void]
  # @param gid [String]
  # @param task_obj [Mocha::Mock]
  # @param fields [Array<String>]
  def expect_task_fetched(gid, fields, task_obj)
    client.expects(:tasks).returns(asana_tasks)
    asana_tasks
      .expects(:find_by_id)
      .with(gid,
            options: { fields: })
      .returns(task_obj)
  end

  # @param task_data [Hash]
  # @return [void]
  def expect_task_data(task_data)
    task.expects(:to_h).returns(task_data.dup)
    task.expects(:name).returns(nil)
  end

  # @return [void]
  def test_task_completed_event_true
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [
        {
          'action' => 'changed',
          'fields' => ['completed'],
          'resource_type' => 'task',
          'checkoff:resource.gid' => '456',
          'checkoff:fetched.completed' => true,
        },
      ]
      expect_task_fetched('456', ['completed_at'], task)
      task.expects(:completed_at).returns(Time.now)
    end

    assert(asana_event_filter.matches?(TASK_COMPLETED_EVENT))
  end

  # @return [void]
  def test_matches_on_parent_gid_true
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [{ 'checkoff:parent.gid' => '90' }]
    end

    assert(asana_event_filter.matches?(TASK_REMOVED_FROM_SECTION_EVENT))
  end

  # @return [void]
  def test_matches_on_bad_key_raises
    asana_event_filter = get_test_object(Checkoff::Internal::AsanaEventFilter) do
      mocks[:filters] = [{ 'checkoff:bogus' => '90' }]
    end
    e = assert_raises(RuntimeError) do
      asana_event_filter.matches?(TASK_REMOVED_FROM_SECTION_EVENT)
    end

    assert_match(/Unknown filter key checkoff:bogus/, e.message)
  end

  def respond_like_instance_of
    {
      filters: Array,
      clients: Checkoff::Clients,
      tasks: Checkoff::Tasks,
      client: Asana::Client,
    }
  end

  def respond_like
    {}
  end
end
