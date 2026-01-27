# frozen_string_literal: true

module ChaosToTheRescue
  # Rails integration via Railtie
  class Railtie < Rails::Railtie
    railtie_name :chaos_to_the_rescue

    # Make RescueFrom available to ActionController
    initializer "chaos_to_the_rescue.action_controller" do
      ActiveSupport.on_load(:action_controller) do
        require "chaos_to_the_rescue/rescue_from"
      end
    end

    # Log when ChaosToTheRescue is loaded in Rails
    config.after_initialize do
      if ChaosToTheRescue.configuration.enabled
        Rails.logger.info("[ChaosToTheRescue] Enabled - method generation and rescue suggestions are active")
      else
        Rails.logger.info("[ChaosToTheRescue] Disabled - use ChaosToTheRescue.configure to enable")
      end
    end
  end
end
