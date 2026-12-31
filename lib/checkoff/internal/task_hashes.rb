# frozen_string_literal: true

module Checkoff
  module Internal
    # Builds on the standard API representation of an Asana task with some
    # convenience keys.
    class TaskHashes
      # @param task [Asana::Resources::Task]
      # @return [Hash]
      # @rbs return: Checkoff::Tasks::task_hash
      def task_to_h(task)
        # @type [Hash{String => Object}]
        task_hash = task.to_h
        task_hash['unwrapped'] = {}
        unwrap_custom_fields(task_hash)
        unwrap_all_memberships(task_hash)
        task_hash['task'] = task.name
        task_hash
      end

      # @param task_data [Hash{String => Object}]
      # @param client [Asana::Client]
      #
      # @return [Asana::Resources::Task]
      def h_to_task(task_data, client:)
        # copy of task_data without the 'unwrapped' key
        clean_task_data = task_data.dup
        clean_task_data.delete('unwrapped')
        Asana::Resources::Task.new(clean_task_data, client:)
      end

      private

      # @param task_hash [Hash]
      # @return [void]
      def unwrap_custom_fields(task_hash)
        # @type [Array<Hash{String => Object}>,nil]
        custom_fields = task_hash.fetch('custom_fields', nil)

        return if custom_fields.nil?

        unwrapped_custom_fields = custom_fields.group_by do |cf|
          cf['name']
        end.transform_values(&:first)
        task_hash['unwrapped']['custom_fields'] = unwrapped_custom_fields
      end

      # @param task_hash [Hash{String => Object}]
      # @rbs task_hash: Checkoff::Tasks::task_hash
      # @param memberships [Array<Hash>]
      #
      # @return [void]
      def add_user_task_list(task_hash, memberships)
        return unless task_hash.key? 'assignee_section'

        assignee_section = task_hash.fetch('assignee_section')
        assignee = assignee_hash(task_hash)
        memberships << {
          'section' => assignee_section.dup,
          'project' => {
            'gid' => assignee.fetch('gid'),
            'name' => :my_tasks,
          },
        }
      end

      # @param task_hash [Hash{String => Object}]
      # @rbs task_hash: Checkoff::Tasks::task_hash
      # @return [Hash{String => Object}]
      def assignee_hash(task_hash)
        assignee = task_hash.fetch('assignee')
        raise "Expected assignee to be a Hash, got #{assignee.class}" unless assignee.is_a?(Hash)

        assignee
      end

      # @param memberships [Array<Hash>]
      # @rbs memberships: Array[Checkoff::Tasks::membership]
      # @param resource [String]
      # @param key [String]
      #
      # @return [Hash{String => Hash}]
      # @rbs return: Hash[String | Symbol, Checkoff::Tasks::membership]
      def memberships_by(memberships, resource, key)
        # Asana sends a section or project name only when the request asks for it
        keyed = memberships.select { |membership| membership.fetch(resource).key?(key) }
        grouped = keyed.group_by { |membership| membership.fetch(resource).fetch(key) }
        grouped.transform_values { |group| group.fetch(0) }
      end

      # @param task_hash [Hash{String => Object}]
      # @rbs task_hash: Checkoff::Tasks::task_hash
      # @return [void]
      def unwrap_all_memberships(task_hash)
        memberships = task_hash.fetch('memberships', []).dup
        add_user_task_list(task_hash, memberships)
        # @type [Hash{String => Object}]
        unwrapped = task_hash.fetch('unwrapped')
        unwrapped['membership_by_section_gid'] = memberships_by(memberships, 'section', 'gid')
        unwrapped['membership_by_section_name'] = memberships_by(memberships, 'section', 'name')
        unwrapped['membership_by_project_gid'] = memberships_by(memberships, 'project', 'gid')
        unwrapped['membership_by_project_name'] = memberships_by(memberships, 'project', 'name')
      end
    end
  end
end
