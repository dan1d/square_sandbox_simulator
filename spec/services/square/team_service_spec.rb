# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Services::Square::TeamService do
  before { stub_square_credentials }

  let(:service) { described_class.new }
  let(:base_url) { "https://connect.squareupsandbox.com/v2" }

  describe "#create_team_member" do
    it "creates a team member with name" do
      stub_request(:post, "#{base_url}/team-members")
        .with do |req|
          body = JSON.parse(req.body)
          body["team_member"]["given_name"] == "Alex" &&
            body["team_member"]["family_name"] == "Manager"
        end
        .to_return(
          status: 200,
          body: {
            team_member: {
              id: "TM_001",
              given_name: "Alex",
              family_name: "Manager",
              status: "ACTIVE",
              created_at: "2024-01-01T00:00:00Z",
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      member = service.create_team_member(given_name: "Alex", family_name: "Manager")

      expect(member["id"]).to eq("TM_001")
      expect(member["given_name"]).to eq("Alex")
      expect(member["status"]).to eq("ACTIVE")
    end

    it "includes email when provided" do
      stub_request(:post, "#{base_url}/team-members")
        .with do |req|
          body = JSON.parse(req.body)
          body["team_member"]["email_address"] == "alex@example.com"
        end
        .to_return(
          status: 200,
          body: {
            team_member: {
              id: "TM_002",
              given_name: "Alex",
              family_name: "Manager",
              email_address: "alex@example.com",
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      member = service.create_team_member(
        given_name: "Alex", family_name: "Manager", email: "alex@example.com",
      )

      expect(member["email_address"]).to eq("alex@example.com")
    end

    it "includes idempotency_key in the request" do
      stub_request(:post, "#{base_url}/team-members")
        .to_return(
          status: 200,
          body: { team_member: { id: "TM_003" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.create_team_member(given_name: "Test", family_name: "User")

      expect(WebMock).to(have_requested(:post, "#{base_url}/team-members")
        .with { |req| JSON.parse(req.body).key?("idempotency_key") })
    end

    it "handles API errors gracefully" do
      stub_request(:post, "#{base_url}/team-members")
        .to_return(
          status: 400,
          body: {
            errors: [
              { category: "INVALID_REQUEST_ERROR", code: "BAD_REQUEST", detail: "Invalid email format" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      expect do
        service.create_team_member(given_name: "Bad", family_name: "Data", email: "not-an-email")
      end.to raise_error(SquareSandboxSimulator::ApiError, /400/)
    end
  end

  describe "#search_team_members" do
    it "searches active team members at the configured location" do
      stub_request(:post, "#{base_url}/team-members/search")
        .with do |req|
          body = JSON.parse(req.body)
          body["query"]["filter"]["location_ids"] == ["TEST_LOCATION_ID"] &&
            body["query"]["filter"]["status"] == "ACTIVE"
        end
        .to_return(
          status: 200,
          body: {
            team_members: [
              { id: "TM_001", given_name: "Alex", family_name: "Manager", status: "ACTIVE" },
              { id: "TM_002", given_name: "Jordan", family_name: "Server", status: "ACTIVE" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      members = service.search_team_members

      expect(members.size).to eq(2)
      expect(members.first["given_name"]).to eq("Alex")
    end

    it "returns empty array when no members found" do
      stub_request(:post, "#{base_url}/team-members/search")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      members = service.search_team_members

      expect(members).to eq([])
    end
  end

  describe "#create_team_member with nil response" do
    it "returns nil when response has no team_member key" do
      stub_request(:post, "#{base_url}/team-members")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      member = service.create_team_member(given_name: "Test", family_name: "User")

      expect(member).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:post, "#{base_url}/team-members")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      member = service.create_team_member(given_name: "Test", family_name: "User")

      expect(member).to be_nil
    end
  end

  describe "#search_team_members with nil response" do
    it "returns empty array when response body is empty" do
      stub_request(:post, "#{base_url}/team-members/search")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      members = service.search_team_members

      expect(members).to eq([])
    end
  end

  describe "#ensure_team_members" do
    it "returns existing members when count is already met" do
      existing = Array.new(5) do |i|
        { "id" => "TM_#{i}", "given_name" => "Member#{i}", "status" => "ACTIVE" }
      end

      stub_request(:post, "#{base_url}/team-members/search")
        .to_return(
          status: 200,
          body: { team_members: existing }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.ensure_team_members(count: 5)

      expect(result.size).to eq(5)
      # Should not have made any create requests
      expect(WebMock).not_to have_requested(:post, "#{base_url}/team-members")
    end

    it "creates missing team members to reach the target count" do
      existing = [
        { "id" => "TM_001", "given_name" => "Alex", "family_name" => "Manager", "status" => "ACTIVE" },
      ]

      stub_request(:post, "#{base_url}/team-members/search")
        .to_return(
          status: 200,
          body: { team_members: existing }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/team-members")
        .to_return(
          status: 200,
          body: { team_member: { id: "TM_NEW", given_name: "New", family_name: "Member" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.ensure_team_members(count: 3)

      # 1 existing + 2 new
      expect(result.size).to eq(3)
      expect(WebMock).to have_requested(:post, "#{base_url}/team-members").times(2)
    end

    it "uses deterministic names from DEFAULT_TEAM_MEMBERS" do
      stub_request(:post, "#{base_url}/team-members/search")
        .to_return(
          status: 200,
          body: { team_members: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/team-members")
        .to_return(
          status: 200,
          body: { team_member: { id: "TM_GEN", given_name: "Generic" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.ensure_team_members(count: 2)

      # First member should be "Alex Manager" from defaults
      expect(WebMock).to have_requested(:post, "#{base_url}/team-members")
        .with { |req|
          body = JSON.parse(req.body)
          body["team_member"]["given_name"] == "Alex" &&
            body["team_member"]["family_name"] == "Manager"
        }.once

      # Second should be "Jordan Server"
      expect(WebMock).to have_requested(:post, "#{base_url}/team-members")
        .with { |req|
          body = JSON.parse(req.body)
          body["team_member"]["given_name"] == "Jordan" &&
            body["team_member"]["family_name"] == "Server"
        }.once
    end

    it "skips nil members when create_team_member returns nil" do
      stub_request(:post, "#{base_url}/team-members/search")
        .to_return(
          status: 200,
          body: { team_members: [] }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      # create_team_member returns nil (no "team_member" key in response)
      stub_request(:post, "#{base_url}/team-members")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.ensure_team_members(count: 2)

      # 0 existing + 0 successful creates (all nil)
      expect(result).to eq([])
      expect(WebMock).to have_requested(:post, "#{base_url}/team-members").times(2)
    end

    it "falls back to Faker for members beyond DEFAULT_TEAM_MEMBERS" do
      # Pre-fill with 5 defaults so next one uses Faker
      existing = Array.new(5) do |i|
        { "id" => "TM_#{i}", "given_name" => "Existing#{i}", "status" => "ACTIVE" }
      end

      stub_request(:post, "#{base_url}/team-members/search")
        .to_return(
          status: 200,
          body: { team_members: existing }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      stub_request(:post, "#{base_url}/team-members")
        .to_return(
          status: 200,
          body: { team_member: { id: "TM_FAKER", given_name: "Faker" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      result = service.ensure_team_members(count: 6)

      expect(result.size).to eq(6)
      expect(WebMock).to have_requested(:post, "#{base_url}/team-members").once
    end
  end
end
