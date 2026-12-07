# frozen_string_literal: true

require "courrier/email/rendering"
require "courrier/email/address"
require "courrier/email/layouts"
require "courrier/email/options"
require "courrier/email/provider"

module Courrier
  class Email
    include Rendering

    attr_accessor :provider, :api_key, :default_url_options, :options, :queue_options

    @queue_options = {}

    class << self
      %w[provider api_key from reply_to cc bcc layouts default_url_options].each do |attribute|
        define_method(attribute) do
          instance_variable_get("@#{attribute}") ||
            (superclass.respond_to?(attribute) ? superclass.send(attribute) : nil) ||
            (["provider", "api_key"].include?(attribute) ? Courrier.configuration&.email&.[](attribute.to_sym) : Courrier.configuration&.send(attribute))
        end

        define_method("#{attribute}=") do |value|
          instance_variable_set("@#{attribute}", value)
        end
      end

      def configure(**options)
        options.each { |key, value| send("#{key}=", value) if respond_to?("#{key}=") }
      end
      alias_method :set, :configure

      def queue_options
        @queue_options ||= {}
      end

      attr_writer :queue_options, :headers

      def headers(**options)
        return @headers = options unless options.empty?
        return @headers if @headers

        superclass.respond_to?(:headers) ? superclass.headers : {}
      end

      def enqueue(**options)
        self.queue_options = options
      end
      alias_method :enqueue_with, :enqueue

      def layout(**options)
        self.layouts = options
      end

      def before_deliver(&block)
        (@before_deliver ||= []) << block
      end

      def after_deliver(&block)
        (@after_deliver ||= []) << block
      end

      def before_deliver_callbacks
        return @before_deliver if @before_deliver
        return superclass.before_deliver_callbacks if superclass.respond_to?(:before_deliver_callbacks)

        []
      end

      def after_deliver_callbacks
        return @after_deliver if @after_deliver
        return superclass.after_deliver_callbacks if superclass.respond_to?(:after_deliver_callbacks)

        []
      end

      def deliver(**options)
        new(options).deliver_now
      end
      alias_method :deliver_now, :deliver

      def inherited(subclass)
        super
      end
    end

    def initialize(options = {})
      @provider = options[:provider] || self.class.provider || Courrier.configuration&.email&.[](:provider)
      @api_key = options[:api_key] || self.class.api_key || Courrier.configuration&.email&.[](:api_key)

      @default_url_options = self.class.default_url_options.merge(options[:default_url_options] || {})
      @context_options = options.except(:provider, :api_key, :from, :to, :reply_to, :cc, :bcc, :subject, :text, :html)
      @options = Email::Options.new(
        options.merge(
          from: options[:from] || self.class.from || Courrier.configuration&.from,
          reply_to: options[:reply_to] || self.class.reply_to || Courrier.configuration&.reply_to,
          cc: options[:cc] || self.class.cc || Courrier.configuration&.cc,
          bcc: options[:bcc] || self.class.bcc || Courrier.configuration&.bcc,
          subject: subject,
          text: text,
          html: in_html_context { html },
          auto_generate_text: Courrier.configuration&.auto_generate_text,
          layouts: Courrier::Email::Layouts.new(self).build
        )
      )
    end

    def deliver
      if delivery_disabled?
        Courrier.configuration&.logger&.info "[Courrier] Email delivery skipped: delivery is disabled via environment variable"

        return nil
      end

      return nil if self.class.before_deliver_callbacks.any? { |callback| callback.call(self) == false }

      Provider.new(
        provider: @provider,
        api_key: @api_key,
        options: @options,
        provider_options: Courrier.configuration&.providers&.[](@provider.to_s.downcase.to_sym),
        context_options: @context_options,
        custom_headers: self.class.headers
      ).deliver.tap do |result|
        Test.record(self, result)

        self.class.after_deliver_callbacks.each { |callback| callback.call(self, result) }
      end
    end
    alias_method :deliver_now, :deliver

    private

    def delivery_disabled?
      ENV["COURRIER_EMAIL_DISABLED"] == "true" || ENV["COURRIER_EMAIL_ENABLED"] == "false"
    end
  end
end
