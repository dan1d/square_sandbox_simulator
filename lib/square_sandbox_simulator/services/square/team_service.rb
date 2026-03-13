# frozen_string_literal: true

require "faker"

module SquareSandboxSimulator
  module Services
    module Square
      # Manages Square team members
      class TeamService < BaseService
        # Create a team member
        # @param given_name [String] First name
        # @param family_name [String] Last name
        # @param email [String, nil] Email address
        # @return [Hash, nil] Team member response
        def create_team_member(given_name:, family_name:, email: nil)
          logger.info "Creating team member: #{given_name} #{family_name}"

          team_member_data = {
            "given_name" => given_name,
            "family_name" => family_name,
          }
          team_member_data["email_address"] = email if email

          # Assign to the configured location
          payload = {
            "team_member" => team_member_data,
          }

          response = request(:post, "team-members",
                             payload: payload,
                             resource_type: "TeamMember")

          member = response&.dig("team_member")
          logger.info "Team member created: #{member["id"]}" if member
          member
        end

        # Search team members
        # @return [Array<Hash>] Array of team members
        def search_team_members
          logger.info "Searching team members..."

          payload = {
            "query" => {
              "filter" => {
                "location_ids" => [config.location_id],
                "status" => "ACTIVE",
              },
            },
          }

          response = request(:post, "team-members/search",
                             payload: payload,
                             resource_type: "TeamMember")

          members = response&.dig("team_members") || []
          logger.info "Found #{members.size} team members"
          members
        end

        # Default team member data for deterministic setup
        DEFAULT_TEAM_MEMBERS = [
          { given: "Alex", family: "Manager" },
          { given: "Jordan", family: "Server" },
          { given: "Casey", family: "Cook" },
          { given: "Riley", family: "Host" },
          { given: "Morgan", family: "Bartender" },
        ].freeze

        # Create sample team members if needed (idempotent)
        # @param count [Integer] Minimum number of team members to ensure exist
        # @return [Array<Hash>] All team members
        def ensure_team_members(count: 5)
          existing = search_team_members
          return existing if existing.size >= count

          needed = count - existing.size
          logger.info "Creating #{needed} sample team members..."

          new_members = []
          needed.times do |i|
            idx = existing.size + i
            if idx < DEFAULT_TEAM_MEMBERS.size
              member_data = DEFAULT_TEAM_MEMBERS[idx]
              given = member_data[:given]
              family = member_data[:family]
            else
              given = Faker::Name.first_name
              family = Faker::Name.last_name
            end

            safe_given = given.downcase.gsub(/[^a-z0-9]/, "")
            safe_family = family.downcase.gsub(/[^a-z0-9]/, "")

            member = create_team_member(
              given_name: given,
              family_name: family,
              email: "#{safe_given}.#{safe_family}@example.com",
            )
            new_members << member if member
          end

          existing + new_members
        end
      end
    end
  end
end
