# frozen_string_literal: true

require 'json'
require 'set'

module Shop
  # A line item in an order.
  class LineItem
    attr_reader :sku, :quantity, :price

    def initialize(sku, quantity, price)
      @sku = sku
      @quantity = quantity
      @price = price
    end

    def total
      quantity * price
    end

    def to_h
      { sku: sku, quantity: quantity, price: price, total: total }
    end
  end

  # An order made of line items, with discounts and taxes.
  class Order
    TAX_RATES = { 'NY' => 0.08875, 'CA' => 0.0725, 'TX' => 0.0625 }.freeze
    STATES = %i[pending paid shipped cancelled].freeze

    attr_reader :items, :state, :region

    def initialize(region:, items: [])
      @region = region
      @items = items
      @state = :pending
      @discounts = []
    end

    def add(sku, quantity: 1, price: 0)
      raise ArgumentError, 'quantity must be positive' unless quantity.positive?

      @items << LineItem.new(sku, quantity, price)
      self
    end

    def discount(code, percent)
      @discounts << { code: code, percent: percent } if percent > 0 && percent <= 100
    end

    def subtotal
      items.sum(&:total)
    end

    def discount_total
      @discounts.reduce(0) do |sum, discount|
        sum + subtotal * discount[:percent] / 100.0
      end
    end

    def tax
      rate = TAX_RATES.fetch(region, 0)
      ((subtotal - discount_total) * rate).round(2)
    end

    def total
      subtotal - discount_total + tax
    end

    def transition(to)
      unless STATES.include?(to)
        raise ArgumentError, "unknown state #{to.inspect}"
      end
      if state == :cancelled
        false
      elsif to == :shipped && state != :paid
        false
      else
        @state = to
        true
      end
    end

    def summary
      lines = items.map do |item|
        format('%-10s x%-3d %8.2f', item.sku, item.quantity, item.total)
      end
      lines << format('%-14s %8.2f', 'Total', total)
      lines.join("\n")
    end

    def to_json(*args)
      { region: region, state: state, items: items.map(&:to_h), total: total }.to_json(*args)
    end

    def self.parse(json)
      data = JSON.parse(json, symbolize_names: true)
      order = new(region: data[:region])
      data[:items].each { |i| order.add(i[:sku], quantity: i[:quantity], price: i[:price]) }
      order
    end

    private

    def unused_helper(a, b)
      c = a + b
      return a
    end
  end

  # Groups orders by region and state.
  class Report
    def initialize(orders)
      @orders = orders
    end

    def by_region
      @orders.group_by(&:region).transform_values { |orders| orders.map(&:total).sum }
    end

    def shipped
      @orders.select { |o| o.state == :shipped }
    end

    def regions
      @orders.map(&:region).to_set
    end

    def busiest
      by_region.max_by { |_, total| total }&.first
    end
  end
end
