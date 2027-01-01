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

        assignee_section = assignee_section_hash(task_hash)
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

      # @param task_hash [Hash{String => Object}]
      # @rbs task_hash: Checkoff::Tasks::task_hash
      # @return [Hash{String => String}, nil]
      def assignee_section_hash(task_hash)
        assignee_section = task_hash.fetch('assignee_section')
        if assignee_section.is_a?(Hash) && !assignee_section.key?('name')
          raise missing_field_message('assignee_section.name', task_hash)
        end

        assignee_section
      end

      # @param field [String]
      # @param task_hash [Hash{String => Object}]
      # @rbs task_hash: Checkoff::Tasks::task_hash
      # @return [String]
      def missing_field_message(field, task_hash)
        "#{field} not found on task #{task_hash['gid']} - did you add '#{field}' in your extra_fields argument?"
      end

      # @param memberships [Array<Hash>]
      # @rbs memberships: Array[Checkoff::Tasks::membership]
      # @param resource [String]
      # @param key [String]
      # @param task_hash [Hash{String => Object}]
      # @rbs task_hash: Checkoff::Tasks::task_hash
      #
      # @return [Hash{String => Hash}]
      # @rbs return: Hash[String | Symbol, Checkoff::Tasks::membership]
      def memberships_by(memberships, resource, key, task_hash)
        grouped = memberships.group_by do |membership|
          membership.fetch(resource).fetch(key) do
            raise missing_field_message("memberships.#{resource}.#{key}", task_hash)
          end
        end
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
        unwrapped['membership_by_section_gid'] = memberships_by(memberships, 'section', 'gid', task_hash)
        unwrapped['membership_by_section_name'] = memberships_by(memberships, 'section', 'name', task_hash)
        unwrapped['membership_by_project_gid'] = memberships_by(memberships, 'project', 'gid', task_hash)
        unwrapped['membership_by_project_name'] = memberships_by(memberships, 'project', 'name', task_hash)
      end
    end
  end
end
