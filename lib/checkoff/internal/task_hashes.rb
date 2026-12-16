# frozen_string_literal: true

module Checkoff
  module Internal
    # Builds on the standard API representation of an Asana task with some
    # convenience keys.
    class TaskHashes
      # @param task [Asana::Resources::Task]
      # @return [Hash]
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
      # @return [Hash{String => Object}]
      def assignee_hash(task_hash)
        assignee = task_hash.fetch('assignee')
        raise "Expected assignee to be a Hash, got #{assignee.class}" unless assignee.is_a?(Hash)

        assignee
      end

      # @param task_hash [Hash{String => Object}]
      # @rbs task_hash: { "unwrapped" => Hash[String, untyped] }
      # @param resource [String]
      # @param memberships [Array<Hash>]
      # @param key [String]
      #
      # @return [void]
      def unwrap_memberships(task_hash, memberships, resource, key)
        # @type [Hash{String => Object}]
        unwrapped = task_hash.fetch('unwrapped') #: Hash[String, untyped]
        unwrapped["membership_by_#{resource}_#{key}"] = memberships.group_by do |membership|
          membership[resource][key]
        end.transform_values(&:first)
      end

      # @param task_hash [Hash{String => Object}]
      # @return [void]
      def unwrap_all_memberships(task_hash)
        # @type [Array<Hash{String => Object}>]
        memberships = task_hash.fetch('memberships', []).dup
        # steep-ignore tool-limitation:pr-360
        add_user_task_list(task_hash, memberships) # steep:ignore ArgumentTypeMismatch
        # steep-ignore tool-limitation:pr-360
        unwrap_memberships(task_hash, memberships, 'section', 'gid') # steep:ignore ArgumentTypeMismatch
        # steep-ignore tool-limitation:pr-360
        unwrap_memberships(task_hash, memberships, 'section', 'name') # steep:ignore ArgumentTypeMismatch
        # steep-ignore tool-limitation:pr-360
        unwrap_memberships(task_hash, memberships, 'project', 'gid') # steep:ignore ArgumentTypeMismatch
        # steep-ignore tool-limitation:pr-360
        unwrap_memberships(task_hash, memberships, 'project', 'name') # steep:ignore ArgumentTypeMismatch
      end
    end
  end
end
