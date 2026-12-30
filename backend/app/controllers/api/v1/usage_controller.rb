module Api
  module V1
    class UsageController < BaseController
      # Covers the current month unless the client names other dates.
      def show
        workspace = find_workspace(params[:workspace_id])
        to = date_param(:to) || Time.now.utc.to_date
        from = date_param(:from) || to.beginning_of_month
        render_data({ from:, to:, rows: Usage::Report.call(workspace:, from:, to:).map(&:to_h),
                      this_month: Usage::Limit.new(workspace.id).to_h })
      end

      private

      def date_param(name)
        Date.strptime(params[name].to_s, "%Y-%m-%d") if params[name].present?
      rescue Date::Error
        raise DomainError.new("invalid_request", "'#{name}' must be a date such as 2026-12-31.", status: :bad_request)
      end
    end
  end
end
