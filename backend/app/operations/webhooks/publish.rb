module Webhooks
  # Tells the applications connected to a workspace what happened. Call it in the transaction that
  # makes it happen, so a message is sent exactly when the change is saved. Messages hold ids and
  # states, not scripts: the receiver reads the rest through the API.
  module Publish
    module_function

    def generation(record)
      publish("generation.#{record.status}", record,
              segment_id: record.segment_id, project_id: record.segment.project.id, asset_id: record.asset_id)
    end

    def render(record)
      publish("render.#{record.status}", record,
              project_id: record.project_id, revision: record.project_revision.number, asset_id: record.asset_id)
    end

    def workflow_run(record)
      approval_id = record.approvals.where(status: "pending").pick(:id) if record.awaiting_approval?
      publish("workflow_run.#{record.status}", record, workflow_id: record.workflow_id, project_id: record.project_id, approval_id:)
    end

    def publish(event, record, **details)
      endpoints = WebhookEndpoint.enabled.where(workspace_id: record.workspace_id).where("? = ANY (events)", event)
      return if endpoints.empty?

      data = { id: record.id, workspace_id: record.workspace_id, status: record.status, **details }
      if record.has_attribute?(:error_code)
        data[:error] = record.error_code && { code: record.error_code, message: record.error_message }
      end
      endpoints.each { WebhookDelivery.queue!(_1, event, data) }
    end
  end
end
