# frozen_string_literal: true

module HealthNudges
  # Auto-generated health nudge copy (preview + Slack).
  # Overall Health may supply an editable plain body for the main message.
  class Message
    include Rails.application.routes.url_helpers

    attr_reader :organization, :health_object

    def initialize(health_object:, organization:, manager_teammate:, spotlight_stats:, url_options: nil, employee_count: 0, custom_body: nil)
      @health_object = health_object.to_s
      @config = Registry.fetch(@health_object)
      @organization = organization
      @manager_teammate = manager_teammate
      @stats = spotlight_stats.symbolize_keys
      @url_options = url_options || default_url_options
      @employee_count = employee_count.to_i
      @custom_body = custom_body.presence
    end

    def manager_name
      person = @manager_teammate.person
      person&.casual_name.presence || person&.first_name.presence || person&.display_name.presence || "there"
    end

    def dashboard_url
      public_send(
        @config.fetch(:dashboard_url_name),
        @organization,
        manager_id: "CompanyTeammate_#{@manager_teammate.id}",
        **dashboard_url_options
      )
    end

    def dashboard_link_label
      @config.fetch(:dashboard_link_label)
    end

    # Why copy posts as its own Slack thread reply after teammate details (when unhealthy).
    def include_importance_thread?
      unhealthy?
    end

    def importance_mrkdwn
      "*Why*\n\n#{@config.fetch(:importance)}"
    end

    def importance_fallback_text
      "Why: #{@config.fetch(:importance)}"
    end

    def importance_slack_blocks
      [
        {
          type: "section",
          text: {
            type: "mrkdwn",
            text: importance_mrkdwn
          }
        }
      ]
    end

    def body_mrkdwn
      return custom_body_mrkdwn if @custom_body.present?

      lines = [
        "*#{@config.fetch(:title)}*",
        "",
        greeting_line,
        "",
        summary_line,
        "",
        closing_line
      ]
      if @employee_count.positive?
        lines << ""
        lines << "Details for each person are in the thread (#{@employee_count} #{'person'.pluralize(@employee_count)})."
      end
      lines.concat([ "", "<#{dashboard_url}|#{dashboard_link_label}>" ])
      lines.join("\n")
    end

    def fallback_text
      if @custom_body.present?
        return "#{@config.fetch(:title)} for #{manager_name}'s team: #{@custom_body.to_s.truncate(200)} Open: #{dashboard_url}"
      end

      parts = [
        "#{@config.fetch(:title)} for #{manager_name}'s team:",
        summary_line,
        "Open: #{dashboard_url}"
      ]
      parts.join(" ")
    end

    def slack_blocks
      [
        {
          type: "section",
          text: {
            type: "mrkdwn",
            text: body_mrkdwn.truncate(3000)
          }
        },
        {
          type: "actions",
          elements: [
            {
              type: "button",
              text: {
                type: "plain_text",
                text: dashboard_link_label,
                emoji: true
              },
              style: "primary",
              url: dashboard_url,
              action_id: "health_nudge_open_dashboard"
            }
          ]
        }
      ]
    end

    def preview_plain
      return @custom_body if @custom_body.present?

      parts = [ strip_mrkdwn(body_mrkdwn) ]
      if include_importance_thread?
        parts << ""
        parts << "(Thread after teammate details)"
        parts << strip_mrkdwn(importance_mrkdwn)
      end
      parts.join("\n")
    end

    # Seed lines for Overall Health editable suggested body (no dashboard URL).
    def suggested_greeting_line
      strip_mrkdwn(greeting_line)
    end

    def suggested_summary_line_plain
      strip_mrkdwn(summary_line)
    end

    def suggested_closing_line
      strip_mrkdwn(closing_line)
    end

    private

    def custom_body_mrkdwn
      lines = [ @custom_body.to_s.strip ]
      if @employee_count.positive?
        lines << ""
        lines << "Details for each person are in the thread (#{@employee_count} #{'person'.pluralize(@employee_count)})."
      end
      lines.join("\n")
    end

    def strip_mrkdwn(text)
      text
        .gsub(/\*(.*?)\*/, '\1')
        .gsub(/<(.*?)\|(.*?)>/, '\2 (\1)')
        .gsub(/<(.*?)>/, '\1')
    end

    def greeting_line
      "Hi #{manager_name} ... #{@config.fetch(:greeting)}."
    end

    def summary_line
      if @config[:summary_style] == :protect_flow
        protect_flow_summary_line
      else
        standard_summary_line
      end
    end

    def standard_summary_line
      total = @stats[:total_employees].to_i
      healthy = @stats[:healthy_count].to_i
      warning = (@stats[:warning_count] || @stats[:ok_count]).to_i
      needs = (@stats[:needs_attention_count] || @stats[:concerning_count]).to_i
      metric = @config.fetch(:metric_label)

      if total.zero?
        "There are no active employees in this view right now."
      else
        "Of *#{total}* #{'person'.pluralize(total)}, *#{healthy}* Healthy, *#{warning}* Warning, " \
          "and *#{needs}* Needs Attention on #{metric}."
      end
    end

    def protect_flow_summary_line
      total = @stats[:total_employees].to_i
      healthy = @stats[:healthy_count].to_i
      needs = (@stats[:needs_attention_count] || @stats[:concerning_count]).to_i
      steady = @stats[:current_steady_signals].to_i
      improved = @stats[:improved_signal_count].to_i

      if total.zero?
        "There are no people in this view right now."
      else
        parts = [
          "Of *#{total}* #{'person'.pluralize(total)}, *#{healthy}* fully healthy this week",
          "*#{needs}* with work remaining"
        ]
        parts << "*#{steady}* steady signals across the team"
        parts << "*#{improved}* signals improved so far" if improved.positive?
        "#{parts.join(', ')}."
      end
    end

    def closing_line
      if @stats[:total_employees].to_i.zero?
        @config.fetch(:empty_closing)
      elsif unhealthy?
        "You're not alone in this ... happy to help untangle anything that needs more context."
      else
        @config.fetch(:healthy_closing)
      end
    end

    def unhealthy?
      return protect_flow_unhealthy? if @config[:summary_style] == :protect_flow

      (@stats[:needs_attention_count] || @stats[:concerning_count]).to_i.positive? ||
        (@stats[:warning_count] || @stats[:ok_count]).to_i.positive?
    end

    def protect_flow_unhealthy?
      needs = (@stats[:needs_attention_count] || @stats[:concerning_count]).to_i
      steady = @stats[:current_steady_signals].to_i
      total_signals = @stats[:total_signal_count].to_i
      needs.positive? || (total_signals.positive? && steady < total_signals)
    end

    def dashboard_url_options
      options = @url_options.dup
      options[:week_start] = @stats[:week_start] if @stats[:week_start].present?
      options
    end

    def default_url_options
      base = Rails.application.config.action_mailer.default_url_options.presence ||
             Rails.application.routes.default_url_options || {}
      base = base.symbolize_keys
      base.reverse_merge(host: "localhost", protocol: "http")
    end
  end
end
