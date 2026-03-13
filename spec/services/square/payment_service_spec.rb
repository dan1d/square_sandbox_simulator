# frozen_string_literal: true

require "spec_helper"

RSpec.describe SquareSandboxSimulator::Services::Square::PaymentService do
  before { stub_square_credentials }

  let(:service) { described_class.new }
  let(:base_url) { "https://connect.squareupsandbox.com/v2" }

  describe "#create_payment" do
    it "creates a card payment with sandbox nonce" do
      stub_request(:post, "#{base_url}/payments")
        .with do |req|
          body = JSON.parse(req.body)
          body["source_id"] == "cnon:card-nonce-ok" &&
            body["amount_money"]["amount"] == 1500 &&
            body["order_id"] == "ORDER_001" &&
            body["location_id"] == "TEST_LOCATION_ID"
        end
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_001",
              status: "COMPLETED",
              amount_money: { amount: 1500, currency: "USD" },
              order_id: "ORDER_001",
              source_type: "CARD",
              card_details: {
                status: "CAPTURED",
                card: { card_brand: "VISA", last_4: "1111" },
              },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.create_payment(order_id: "ORDER_001", amount: 1500)

      expect(payment["id"]).to eq("PAY_001")
      expect(payment["status"]).to eq("COMPLETED")
      expect(payment["amount_money"]["amount"]).to eq(1500)
    end

    it "includes tip_money when tip_amount is provided" do
      stub_request(:post, "#{base_url}/payments")
        .with do |req|
          body = JSON.parse(req.body)
          body["tip_money"]["amount"] == 300
        end
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_002",
              status: "COMPLETED",
              amount_money: { amount: 1500, currency: "USD" },
              tip_money: { amount: 300, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.create_payment(order_id: "ORDER_001", amount: 1500, tip_amount: 300)

      expect(payment["tip_money"]["amount"]).to eq(300)
    end

    it "does not include tip_money when tip_amount is zero" do
      stub_request(:post, "#{base_url}/payments")
        .with do |req|
          body = JSON.parse(req.body)
          !body.key?("tip_money")
        end
        .to_return(
          status: 200,
          body: { payment: { id: "PAY_003", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.create_payment(order_id: "ORDER_001", amount: 1000)

      expect(WebMock).to have_requested(:post, "#{base_url}/payments").once
    end

    it "allows custom source_id" do
      stub_request(:post, "#{base_url}/payments")
        .with do |req|
          body = JSON.parse(req.body)
          body["source_id"] == "cnon:card-nonce-rejected-cvv"
        end
        .to_return(
          status: 200,
          body: { payment: { id: "PAY_004", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.create_payment(
        order_id: "ORDER_001",
        amount: 1000,
        source_id: "cnon:card-nonce-rejected-cvv",
      )

      expect(payment["id"]).to eq("PAY_004")
    end

    it "includes idempotency_key in the request" do
      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: { payment: { id: "PAY_005", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.create_payment(order_id: "ORDER_001", amount: 500)

      expect(WebMock).to(have_requested(:post, "#{base_url}/payments")
        .with { |req| JSON.parse(req.body).key?("idempotency_key") })
    end
  end

  describe "#create_cash_payment" do
    it "creates a cash payment with EXTERNAL source" do
      stub_request(:post, "#{base_url}/payments")
        .with do |req|
          body = JSON.parse(req.body)
          body["source_id"] == "EXTERNAL" &&
            body["external_details"]["type"] == "CASH" &&
            body["amount_money"]["amount"] == 2000
        end
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_CASH_001",
              status: "COMPLETED",
              source_type: "EXTERNAL",
              external_details: { type: "CASH", source: "Cash Register" },
              amount_money: { amount: 2000, currency: "USD" },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.create_cash_payment(order_id: "ORDER_001", amount: 2000)

      expect(payment["id"]).to eq("PAY_CASH_001")
      expect(payment["source_type"]).to eq("EXTERNAL")
      expect(payment["external_details"]["type"]).to eq("CASH")
    end

    it "includes location_id in cash payment" do
      stub_request(:post, "#{base_url}/payments")
        .with do |req|
          body = JSON.parse(req.body)
          body["location_id"] == "TEST_LOCATION_ID"
        end
        .to_return(
          status: 200,
          body: { payment: { id: "PAY_CASH_002", status: "COMPLETED" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.create_cash_payment(order_id: "ORDER_001", amount: 1000)

      expect(WebMock).to have_requested(:post, "#{base_url}/payments").once
    end
  end

  describe "#get_payment" do
    it "fetches a single payment" do
      stub_request(:get, "#{base_url}/payments/PAY_001")
        .to_return(
          status: 200,
          body: {
            payment: {
              id: "PAY_001",
              status: "COMPLETED",
              amount_money: { amount: 1500, currency: "USD" },
              card_details: { card: { card_brand: "VISA", last_4: "1111" } },
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.get_payment("PAY_001")

      expect(payment["id"]).to eq("PAY_001")
      expect(payment["card_details"]["card"]["card_brand"]).to eq("VISA")
    end
  end

  describe "#list_payments" do
    it "lists all payments" do
      stub_request(:get, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {
            payments: [
              { id: "PAY_001", status: "COMPLETED" },
              { id: "PAY_002", status: "COMPLETED" },
            ],
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payments = service.list_payments

      expect(payments.size).to eq(2)
    end

    it "returns empty array when no payments exist" do
      stub_request(:get, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payments = service.list_payments

      expect(payments).to eq([])
    end
  end

  describe "#refund_payment" do
    it "creates a refund for a payment" do
      stub_request(:post, "#{base_url}/refunds")
        .with do |req|
          body = JSON.parse(req.body)
          body["payment_id"] == "PAY_001" &&
            body["amount_money"]["amount"] == 500 &&
            body["reason"] == "Customer request"
        end
        .to_return(
          status: 200,
          body: {
            refund: {
              id: "REFUND_001",
              payment_id: "PAY_001",
              status: "PENDING",
              amount_money: { amount: 500, currency: "USD" },
              reason: "Customer request",
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      refund = service.refund_payment(
        payment_id: "PAY_001",
        amount: 500,
        reason: "Customer request",
      )

      expect(refund["id"]).to eq("REFUND_001")
      expect(refund["status"]).to eq("PENDING")
      expect(refund["amount_money"]["amount"]).to eq(500)
    end

    it "includes idempotency_key in the refund request" do
      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: { refund: { id: "REFUND_002", status: "PENDING" } }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      service.refund_payment(payment_id: "PAY_001", amount: 1000, reason: "Defective")

      expect(WebMock).to(have_requested(:post, "#{base_url}/refunds")
        .with { |req| JSON.parse(req.body).key?("idempotency_key") })
    end
  end

  describe "#create_payment with nil response" do
    it "returns nil when response has no payment key" do
      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.create_payment(order_id: "ORDER_001", amount: 1000)

      expect(payment).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.create_payment(order_id: "ORDER_001", amount: 1000)

      expect(payment).to be_nil
    end
  end

  describe "#create_cash_payment with nil response" do
    it "returns nil when response has no payment key" do
      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.create_cash_payment(order_id: "ORDER_001", amount: 1000)

      expect(payment).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:post, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.create_cash_payment(order_id: "ORDER_001", amount: 1000)

      expect(payment).to be_nil
    end
  end

  describe "#get_payment with nil response" do
    it "returns nil when response has no payment key" do
      stub_request(:get, "#{base_url}/payments/PAY_EMPTY")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.get_payment("PAY_EMPTY")

      expect(payment).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:get, "#{base_url}/payments/PAY_NIL")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      payment = service.get_payment("PAY_NIL")

      expect(payment).to be_nil
    end
  end

  describe "#list_payments with nil response" do
    it "returns empty array when response body is empty" do
      stub_request(:get, "#{base_url}/payments")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      payments = service.list_payments

      expect(payments).to eq([])
    end
  end

  describe "#refund_payment with nil response" do
    it "returns nil when response has no refund key" do
      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      refund = service.refund_payment(payment_id: "PAY_001", amount: 500, reason: "Test")

      expect(refund).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:post, "#{base_url}/refunds")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      refund = service.refund_payment(payment_id: "PAY_001", amount: 500, reason: "Test")

      expect(refund).to be_nil
    end
  end

  describe "#get_refund" do
    it "fetches a single refund" do
      stub_request(:get, "#{base_url}/refunds/REFUND_001")
        .to_return(
          status: 200,
          body: {
            refund: {
              id: "REFUND_001",
              payment_id: "PAY_001",
              status: "COMPLETED",
              amount_money: { amount: 500, currency: "USD" },
              reason: "Customer request",
            },
          }.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      refund = service.get_refund("REFUND_001")

      expect(refund["id"]).to eq("REFUND_001")
      expect(refund["status"]).to eq("COMPLETED")
    end

    it "returns nil when response has no refund key" do
      stub_request(:get, "#{base_url}/refunds/REFUND_EMPTY")
        .to_return(
          status: 200,
          body: {}.to_json,
          headers: { "Content-Type" => "application/json" },
        )

      refund = service.get_refund("REFUND_EMPTY")

      expect(refund).to be_nil
    end

    it "returns nil when response body is empty" do
      stub_request(:get, "#{base_url}/refunds/REFUND_NIL")
        .to_return(
          status: 200,
          body: "",
          headers: { "Content-Type" => "application/json" },
        )

      refund = service.get_refund("REFUND_NIL")

      expect(refund).to be_nil
    end
  end
end
