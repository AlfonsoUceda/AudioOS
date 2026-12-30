module Api
  module V1
    class ProvidersController < BaseController
      def index
        render_data(AudioProviders.registry.each.map { |name, provider| Presenter.provider(name, provider) })
      end
    end
  end
end
