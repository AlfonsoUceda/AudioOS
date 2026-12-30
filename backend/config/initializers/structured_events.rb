# Writes Rails.event notifications as one JSON object per line.
class JsonEventSubscriber
  def emit(event)
    Rails.logger.info(event.slice(:name, :payload, :context, :timestamp).to_json)
  end
end

Rails.event.subscribe(JsonEventSubscriber.new) { |event| event[:name].start_with?("audioos.") }
