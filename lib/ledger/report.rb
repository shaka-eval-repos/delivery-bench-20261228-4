# frozen_string_literal: true

module Ledger
  # Balances per account, sorted by name.
  class Report
    def initialize(entries, account = nil, dates: nil)
      @entries = entries.select do |entry|
        (!account || entry.account == account) && (!dates || dates.cover?(entry.date))
      end
    end

    def balances
      totals = @entries.each_with_object(Hash.new(0)) { |entry, sums| sums[entry.account] += entry.cents }
      totals.reject { |_account, cents| cents.zero? }.sort.to_h
    end

    def to_text
      balances.map { |account, cents| "#{account}: #{money(cents)}\n" }.join
    end

    private

    def money(cents)
      format('%<sign>s%<units>d.%<rest>02d', sign: cents.negative? ? '-' : '', units: cents.abs / 100, rest: cents.abs % 100)
    end
  end
end
