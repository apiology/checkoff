# frozen_string_literal: true

require_relative 'test_helper'
require_relative 'base_asana'
require 'checkoff/cli'

# Test the Checkoff::Tasks class
class TestTasks < BaseAsana
  typed_delegate :sections, Checkoff::Sections
  typed_delegate :asana_task, Class
  typed_delegate :time_class, Time
  typed_delegate :date_class, Date
  typed_delegate :workspaces, Checkoff::Workspaces
  typed_delegate :portfolios, Checkoff::Portfolios

  typed_mock :task, Asana::Resources::Task

  typed_delegate :client, Asana::Client

  typed_mock :project_gid, String
  typed_mock :wrong_project, Asana::Resources::Project
  typed_mock :wrong_project_gid, String
  typed_mock :asana_tasks_client, Asana::ProxiedResourceClasses::Task
  typed_mock :task_gid, String

  typed_mock :default_workspace, Asana::Resources::Workspace
  typed_mock :workspace_gid, String
  typed_mock :task_name, String
  typed_mock :default_assignee_gid, String

  typed_mock :start_on_string, String
  typed_mock :start_on_date_obj, Date
  typed_mock :start_on_time_obj, Time
  typed_mock :start_at_string, String
  typed_mock :start_at_time_obj, Time
  typed_mock :due_at_string, String
  typed_mock :due_at_time_obj, Time
  typed_mock :due_on_string, String
  typed_mock :due_on_date_obj, Date
  typed_mock :due_on_time_obj, Time
  typed_mock :dependency_1_gid, String
  typed_mock :dependency_1_full_task, Asana::Resources::Task
  typed_mock :now, Time
  typed_mock :dependent_1, Asana::Resources::Task
  typed_mock :dependent_1_gid, String

  # @return [void]
  def expect_now_pulled
    time_class.expects(:now).returns(now).at_least_once
  end

  # @return [void]
  # @param less_than_now [Boolean]
  def expect_due_on_parsed(less_than_now:)
    date_class.expects(:parse).with(due_on_string).returns(due_on_date_obj).at_least(0)
    due_on_date_obj.expects(:to_time).returns(due_on_time_obj).at_least(0)
    due_on_time_obj.expects(:<).with(now).returns(less_than_now).at_least(0)
  end

  # @return [void]
  # @param less_than_now [Boolean]
  def expect_start_on_parsed(less_than_now:)
    date_class.expects(:parse).with(start_on_string).returns(start_on_date_obj)
    start_on_date_obj.expects(:to_time).returns(start_on_time_obj).at_least(1)
    start_on_time_obj.expects(:to_time).returns(start_on_time_obj).at_least(0)
    start_on_time_obj.expects(:<).with(now).returns(less_than_now)
  end

  # @return [void]
  # @param less_than_now [Boolean]
  def expect_start_at_parsed(less_than_now:)
    time_class.expects(:parse).with(start_at_string).returns(start_at_time_obj)
    start_at_time_obj.expects(:localtime).returns(start_at_time_obj)
    start_at_time_obj.expects(:to_time).returns(start_at_time_obj).at_least(0)
    start_at_time_obj.expects(:<).with(now).returns(less_than_now)
  end

  # @return [void]
  def mock_task_ready_false_due_in_future_on_date
    expect_dependency_gids_pulled(task, [])
    expect_now_pulled
    allow_task_due(due_on: due_on_string, due_at: nil)
    expect_due_on_parsed(less_than_now: false)
  end

  # @return [void]
  def test_task_ready_false_due_in_future_on_date
    tasks = get_test_object(Checkoff::Tasks) do
      mock_task_ready_false_due_in_future_on_date
    end

    refute(tasks.task_ready?(task))
  end

  # @return [void]
  def mock_task_ready_true_start_in_past
    expect_dependency_gids_pulled(task, [])
    allow_task_due(start_on: start_on_string, due_on: due_on_string, due_at: nil)
    expect_now_pulled
    expect_start_on_parsed(less_than_now: true)
    expect_due_on_parsed(less_than_now: false)
  end

  # @return [void]
  def test_task_ready_true_start_in_past
    tasks = get_test_object(Checkoff::Tasks) do
      mock_task_ready_true_start_in_past
    end

    assert(tasks.task_ready?(task))
  end

  # @return [void]
  def mock_task_ready_true_start_in_past_time
    expect_dependency_gids_pulled(task, [])
    allow_task_due(start_at: start_at_string, due_on: due_on_string, due_at: nil)
    expect_now_pulled
    expect_start_at_parsed(less_than_now: true)
    expect_due_on_parsed(less_than_now: false)
  end

  # @return [void]
  def test_task_ready_true_start_in_past_time
    tasks = get_test_object(Checkoff::Tasks) do
      mock_task_ready_true_start_in_past_time
    end

    assert(tasks.task_ready?(task))
  end

  # @return [void]
  # @param less_than_now [Boolean]
  def expect_due_at_parsed(less_than_now:)
    time_class.expects(:parse).with(due_at_string).returns(due_at_time_obj)
    due_at_time_obj.expects(:localtime).returns(due_at_time_obj)
    due_at_time_obj.expects(:to_time).returns(due_at_time_obj).at_least(0)
    time_class.expects(:now).returns(now)
    due_at_time_obj.expects(:<).with(now).returns(less_than_now)
  end

  # @return [void]
  def mock_task_ready_false_due_in_future_at_time
    expect_dependency_gids_pulled(task, [])
    allow_task_due(due_on: nil, due_at: due_at_string)
    expect_due_at_parsed(less_than_now: false)
  end

  # @return [void]
  def test_task_ready_false_due_in_future_at_time
    tasks = get_test_object(Checkoff::Tasks) do
      mock_task_ready_false_due_in_future_at_time
    end

    refute(tasks.task_ready?(task))
  end

  # @return [void]
  # @param dependency_gids [Array<Hash>]
  # @param task [Mocha::Mock]
  def expect_dependency_gids_pulled(task, dependency_gids)
    task.expects(:instance_variable_get).with(:@dependencies).returns(dependency_gids)
  end

  # @return [void]
  def test_task_ready_true_no_due_anything
    tasks = get_test_object(Checkoff::Tasks) do
      expect_dependency_gids_pulled(task, [])
      allow_task_due(due_on: nil, due_at: nil)
    end

    assert(tasks.task_ready?(task))
  end

  # @return [void]
  def expect_asana_tasks_client_pulled
    client.expects(:tasks).returns(asana_tasks_client)
  end

  # @return [Array<String>]
  def default_fields
    ['completed_at', 'due_at', 'due_on', 'memberships.project.gid', 'memberships.project.name',
     'memberships.section.name', 'name', 'start_at', 'start_on', 'tags']
  end

  # @return [Array<String>]
  # @param extra_fields [Array<String>]
  def fields_including(extra_fields)
    (default_fields + extra_fields).sort.uniq
  end

  # @return [void]
  # @param dependency_full_task [Mocha::Mock]
  # @param dependency_gid [Mocha::Mock]
  # @param completed [Boolean]
  def expect_dependency_completion_pulled(dependency_gid, dependency_full_task,
                                          completed)
    expect_task_options_pulled(extra_fields: [], only_uncompleted: false)
    expect_asana_tasks_client_pulled
    asana_tasks_client.expects(:find_by_id)
      .with(dependency_gid, options: { fields: fields_including(['dependencies']) })
      .returns(dependency_full_task)
    dependency_full_task.expects(:completed_at).returns(completed ? 'some time' : nil)
  end

  # @return [void]
  def mock_task_ready_false_dependency
    allow_task_due(due_on: nil, due_at: nil)
    expect_dependency_gids_pulled(task, [{ 'gid' => dependency_1_gid }])
    expect_dependency_completion_pulled(dependency_1_gid, dependency_1_full_task,
                                        false)
  end

  # @return [void]
  def test_task_ready_false_dependency
    tasks = get_test_object(Checkoff::Tasks) do
      mock_task_ready_false_dependency
    end

    refute(tasks.task_ready?(task))
  end

  # @return [void]
  def test_task_ready_false_dependency_cached
    tasks = get_test_object(Checkoff::Tasks) do
      allow_task_due(due_on: nil, due_at: nil)
      task.expects(:instance_variable_get).with(:@dependencies)
        .returns([{ 'gid' => dependency_1_gid }])
      expect_dependency_completion_pulled(dependency_1_gid, dependency_1_full_task,
                                          false)
    end

    refute(tasks.task_ready?(task))
  end

  # @return [void]
  # @param dependency_gid [Mocha::Mock]
  def expect_dependency_missing(dependency_gid)
    expect_task_options_pulled(extra_fields: [], only_uncompleted: false)
    expect_asana_tasks_client_pulled
    asana_tasks_client.expects(:find_by_id)
      .with(dependency_gid, options: { fields: fields_including(['dependencies']) })
      .returns(nil)
  end

  # @return [void]
  def mock_task_ready_false_dependency_missing
    allow_task_due(due_on: nil, due_at: nil)
    expect_dependency_gids_pulled(task, [{ 'gid' => dependency_1_gid }])
    expect_dependency_missing(dependency_1_gid)
  end

  # @return [void]
  def test_task_ready_false_dependency_missing
    tasks = get_test_object(Checkoff::Tasks) do
      mock_task_ready_false_dependency_missing
    end

    refute(tasks.task_ready?(task))
  end

  # @return [void]
  # @param due_at [Mocha::Mock, NilClass]
  # @param due_on [Mocha::Mock, NilClass]
  # @param start_at [Mocha::Mock, NilClass]
  # @param start_on [Mocha::Mock, NilClass]
  def allow_task_due(start_on: nil, start_at: nil, due_on: nil, due_at: nil)
    allow_start_at_pulled(task, start_at)
    allow_start_on_pulled(task, start_on)
    allow_due_at_pulled(task, due_at)
    allow_due_on_pulled(task, due_on)
  end

  # @return [void]
  # @param start_at [Mocha::Mock, NilClass]
  # @param task [Mocha::Mock]
  def allow_start_at_pulled(task, start_at)
    task.expects(:start_at).returns(start_at).at_least(0)
  end

  # @param start_on [Mocha::Mock, NilClass]
  # @return [void]
  # @param task [Mocha::Mock]
  def allow_start_on_pulled(task, start_on)
    task.expects(:start_on).returns(start_on).at_least(0)
  end

  # @return [void]
  # @param due_at [Mocha::Mock, NilClass]
  # @param task [Mocha::Mock]
  def allow_due_at_pulled(task, due_at)
    task.expects(:due_at).returns(due_at).at_least(0)
  end

  # @param due_on [Mocha::Mock, NilClass]
  # @param task [Mocha::Mock]
  # @return [void]
  def allow_due_on_pulled(task, due_on)
    task.expects(:due_on).returns(due_on).at_least(0)
  end

  # @return [void]
  def test_url_of_task
    tasks = get_test_object(Checkoff::Tasks) do
      task.expects(:gid).returns('my_gid')
    end

    assert_equal('https://app.asana.com/0/0/my_gid/f', tasks.url_of_task(task))
  end

  # @return [void]
  def expect_task_created
    mocks[:asana_task].expects(:create).with(client,
                                             assignee: default_assignee_gid,
                                             workspace: workspace_gid,
                                             name: task_name)
  end

  # @return [void]
  def mock_add_task
    mocks[:config].expects(:fetch).with(:default_assignee_gid)
      .returns(default_assignee_gid)
    expect_task_created
  end

  # @return [void]
  def test_add_task
    tasks = get_test_object(Checkoff::Tasks) do
      mock_add_task
    end
    tasks.send(:add_task, task_name, workspace_gid:)
  end

  # @return [void]
  def test_update_task_due_at_and_completed
    tasks = get_test_object(Checkoff::Tasks) do
      expect_asana_tasks_client_pulled
      asana_tasks_client.expects(:update_task)
        .with(task_gid:, due_at: '2026-12-02T16:30:00Z', completed: true)
        .returns(task)
    end

    assert_equal(task,
                 tasks.update_task(task_gid,
                                   due_at: Time.new(2026, 12, 2, 11, 30, 0, '-05:00'),
                                   completed: true))
  end

  # @return [void]
  def test_update_task_due_on
    tasks = get_test_object(Checkoff::Tasks) do
      expect_asana_tasks_client_pulled
      asana_tasks_client.expects(:update_task)
        .with(task_gid:, due_on: '2026-12-03')
        .returns(task)
    end

    assert_equal(task, tasks.update_task(task_gid, due_on: Date.new(2026, 12, 3)))
  end

  typed_mock :workspace_name, String
  typed_mock :project_name, String
  typed_mock :section_name, String
  typed_mock :project, Asana::Resources::Project

  # @return [void]
  def expect_tasks_from_project_pulled
    projects.expects(:tasks_from_project)
      .with(project,
            only_uncompleted: false,
            extra_fields: [])
      .returns([task])
    task.expects(:name).returns(task_name)
  end

  # @return [void]
  def expect_project_pulled
    projects.expects(:project_or_raise).with(workspace_name, project_name)
      .returns(project)
  end

  # @param extra_fields [Array<String>]
  # @return [void]
  def expect_task_by_gid_pulled(extra_fields: [])
    task.expects(:gid).returns(task_gid)
    expect_task_options_pulled(extra_fields: [], only_uncompleted: true)
    expect_asana_tasks_client_pulled
    asana_tasks_client.expects(:find_by_id).with(task_gid,
                                                 options: {
                                                   fields: fields_including(extra_fields),
                                                   completed_since: '9999-12-01',
                                                 })
      .returns(task)
  end

  # @return [void]
  def expect_tasks_from_section_pulled
    sections.expects(:tasks).with(workspace_name, project_name, section_name,
                                  only_uncompleted: false,
                                  extra_fields: []).returns([task])
    task.expects(:name).returns(task_name)
    expect_task_by_gid_pulled(extra_fields: ['dependencies'])
  end

  typed_mock :projects, Checkoff::Projects

  # @param extra_fields [Array<String>]
  # @param only_uncompleted [Boolean]
  # @return [void]
  def expect_task_options_pulled(extra_fields:, only_uncompleted:)
    sections.expects(:projects).returns(projects).at_least(0)
    real_projects = Checkoff::Projects.new(client:, workspaces:)
    projects.expects(:task_options).with(extra_fields:, only_uncompleted:)
      .returns(real_projects.task_options(extra_fields:, only_uncompleted:))
  end

  # @return [void]
  def mock_task_with_section
    expect_tasks_from_section_pulled
  end

  # @return [void]
  def test_task_with_section
    tasks = get_test_object(Checkoff::Tasks) { mock_task_with_section }
    returned_task = tasks.task(workspace_name, project_name, task_name,
                               only_uncompleted: true, section_name:)

    assert_equal(task, returned_task)
  end

  # @return [void]
  def mock_task
    expect_project_pulled
    expect_tasks_from_project_pulled
    expect_task_by_gid_pulled(extra_fields: ['dependencies'])
  end

  # @return [void]
  def test_task
    tasks = get_test_object(Checkoff::Tasks) { mock_task }
    returned_task = tasks.task(workspace_name, project_name, task_name,
                               only_uncompleted: true)

    assert_equal(task, returned_task)
  end

  # @return [void]
  def test_in_portfolio_more_than_once
    tasks = get_test_object(Checkoff::Tasks) do
      portfolios.expects(:projects_in_portfolio).with('workspace_name', 'portfolio name')
        .returns([])
      task.expects(:memberships).returns([])
    end

    refute(tasks.in_portfolio_more_than_once?(task, 'portfolio name',
                                              workspace_name: 'workspace_name'))
  end

  # @return [void]
  def test_in_portfolio_more_than_once_true
    tasks = get_test_object(Checkoff::Tasks) do
      portfolio_project = mock('portfolio_project')
      portfolio_project.expects(:gid).returns(project_gid)
      portfolios.expects(:projects_in_portfolio).with('workspace_name', 'portfolio name')
        .returns([portfolio_project])
      memberships = [
        { 'project' => { 'gid' => project_gid } },
        { 'project' => { 'gid' => project_gid } },
      ]
      task.expects(:memberships).returns(memberships)
    end

    assert(tasks.in_portfolio_more_than_once?(task, 'portfolio name',
                                              workspace_name: 'workspace_name'))
  end

  # @return [void]
  def test_gid_for_task
    tasks = get_test_object(Checkoff::Tasks) do
      sections.expects(:projects).returns(projects).at_least_once
      projects.expects(:project_or_raise).with(workspace_name, project_name).returns(project)
      projects.expects(:tasks_from_project)
        .with(project, only_uncompleted: false, extra_fields: [])
        .returns([task])
      task.expects(:name).returns(task_name)
      task.expects(:gid).returns(task_gid)
    end

    assert_equal(task_gid,
                 tasks.gid_for_task(workspace_name, project_name, :unspecified, task_name))
  end

  # @return [void]
  def test_gid_for_task_not_found
    tasks = get_test_object(Checkoff::Tasks) do
      sections.expects(:projects).returns(projects).at_least_once
      projects.expects(:project_or_raise).with(workspace_name, project_name).returns(project)
      projects.expects(:tasks_from_project)
        .with(project, only_uncompleted: false, extra_fields: [])
        .returns([])
    end

    assert_nil(tasks.gid_for_task(workspace_name, project_name, :unspecified, task_name))
  end

  # @return [void]
  def test_task_to_h
    tasks = get_test_object(Checkoff::Tasks) do
      task.expects(:to_h).returns({ 'name' => 'foo' })
      task.expects(:name).returns('foo')
    end

    assert_equal('foo', tasks.task_to_h(task).fetch('task'))
  end

  # @return [void]
  def expect_default_workspace_name_pulled
    workspaces.expects(:default_workspace).returns(default_workspace)
    default_workspace.expects(:name).returns('default workspace')
  end

  # @return [void]
  def mock_in_portfolio_named_false_no_projects_no_memberships
    expect_default_workspace_name_pulled
    portfolios.expects(:projects_in_portfolio).with('default workspace', 'portfolio name')
      .returns([])
    task.expects(:memberships).returns([])
  end

  # @return [void]
  def test_in_portfolio_named_false_no_projects_no_memberships
    tasks = get_test_object(Checkoff::Tasks) do
      mock_in_portfolio_named_false_no_projects_no_memberships
    end

    refute(tasks.in_portfolio_named?(task, 'portfolio name'))
  end

  # @return [void]
  def mock_in_portfolio_named_false_no_projects_but_memberships
    expect_default_workspace_name_pulled
    portfolios.expects(:projects_in_portfolio).with('default workspace', 'portfolio name')
      .returns([])
    memberships = [{ 'project' => { 'gid' => project_gid } }]
    task.expects(:memberships).returns(memberships)
  end

  # @return [void]
  def test_in_portfolio_named_false_no_projects_but_memberships
    tasks = get_test_object(Checkoff::Tasks) do
      mock_in_portfolio_named_false_no_projects_but_memberships
    end

    refute(tasks.in_portfolio_named?(task, 'portfolio name'))
  end

  # @return [void]
  def mock_in_portfolio_named_false_projects_wrong_memberships
    expect_default_workspace_name_pulled
    portfolios.expects(:projects_in_portfolio).with('default workspace', 'portfolio name')
      .returns([wrong_project])
    wrong_project.expects(:gid).returns(wrong_project_gid)
    memberships = [{ 'project' => { 'gid' => project_gid } }]
    task.expects(:memberships).returns(memberships)
  end

  # @return [void]
  def test_in_portfolio_named_false_projects_wrong_memberships
    tasks = get_test_object(Checkoff::Tasks) do
      mock_in_portfolio_named_false_projects_wrong_memberships
    end

    refute(tasks.in_portfolio_named?(task, 'portfolio name'))
  end

  # @return [void]
  def test_date_or_time_field_by_name
    tasks = get_test_object(Checkoff::Tasks) do
      task.expects(:due_at).returns(due_at_string).at_least(1)
      time_class.expects(:parse).with(due_at_string).returns(due_at_time_obj)
      due_at_time_obj.expects(:localtime).returns(due_at_time_obj)
    end

    assert_equal(due_at_time_obj, tasks.date_or_time_field_by_name(task, :due))
  end

  # @return [void]
  def test_h_to_task
    tasks = get_test_object(Checkoff::Tasks)
    task = tasks.h_to_task({ 'name' => 'foo' })

    assert_equal('foo', task.name)
  end

  # @return [void]
  def test_all_dependent_tasks_empty
    tasks = get_test_object(Checkoff::Tasks) do
      task.expects(:instance_variable_get).with(:@dependents).returns(nil)
    end

    assert_empty(tasks.all_dependent_tasks(task))
  end

  # @return [void]
  def test_all_dependent_tasks_one
    tasks = get_test_object(Checkoff::Tasks) do
      task.expects(:instance_variable_get).with(:@dependents).returns([{ 'gid' => dependent_1_gid }])

      expect_task_options_pulled(extra_fields: ['dependents'], only_uncompleted: true)
      expect_asana_tasks_client_pulled
      asana_tasks_client.expects(:find_by_id).with(dependent_1_gid,
                                                   options: { fields: fields_including(%w[dependencies dependents]),
                                                              completed_since: '9999-12-01' })
        .returns(dependent_1)
      dependent_1.expects(:instance_variable_get).with(:@dependents).returns([])
    end

    assert_equal([dependent_1], tasks.all_dependent_tasks(task))
  end

  # @return [void]
  def test_all_dependent_tasks_skips_missing_dependent
    tasks = get_test_object(Checkoff::Tasks) do
      task.expects(:instance_variable_get).with(:@dependents).returns([{ 'gid' => dependent_1_gid }])

      expect_task_options_pulled(extra_fields: ['dependents'], only_uncompleted: true)
      expect_asana_tasks_client_pulled
      asana_tasks_client.expects(:find_by_id).returns(nil)
    end

    assert_empty(tasks.all_dependent_tasks(task))
  end

  # @return [void]
  def test_in_portfolio_named_default_workspace_without_name
    tasks = get_test_object(Checkoff::Tasks) do
      workspaces.expects(:default_workspace).returns(default_workspace)
      default_workspace.expects(:name).returns(nil)
    end
    e = assert_raises(RuntimeError) { tasks.in_portfolio_named?(task, 'portfolio name') }

    assert_equal('Default workspace has no name', e.message)
  end

  # @return [void]
  def test_as_cache_key
    tasks = get_test_object(Checkoff::Tasks)

    assert_empty(tasks.as_cache_key)
  end

  # @return [void]
  def test_in_portfolio_named_memberships_not_requested
    tasks = get_test_object(Checkoff::Tasks) do
      portfolios.expects(:projects_in_portfolio).with('workspace_name', 'portfolio name')
        .returns([])
      task.expects(:memberships).returns(nil)
      task.expects(:gid).returns('123')
    end

    e = assert_raises(RuntimeError) do
      tasks.in_portfolio_named?(task, 'portfolio name', workspace_name: 'workspace_name')
    end

    assert_match(/did you add 'memberships' in your extra_fields argument/, e.message)
  end

  # @return [void]
  def test_in_portfolio_more_than_once_memberships_not_requested
    tasks = get_test_object(Checkoff::Tasks) do
      portfolios.expects(:projects_in_portfolio).with('workspace_name', 'portfolio name')
        .returns([])
      task.expects(:memberships).returns(nil)
      task.expects(:gid).returns('123')
    end

    e = assert_raises(RuntimeError) do
      tasks.in_portfolio_more_than_once?(task, 'portfolio name', workspace_name: 'workspace_name')
    end

    assert_match(/did you add 'memberships' in your extra_fields argument/, e.message)
  end
end
