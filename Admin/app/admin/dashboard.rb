ActiveAdmin.register_page "Dashboard" do
  menu priority: 1, label: proc{ I18n.t("active_admin.dashboard") }

  content title: proc{ I18n.t("active_admin.dashboard") } do

    if current_admin_user.super?
      stats_collection = Dashboard::ViewControllerHelper.call
      puma_stats = stats_collection[:puma_stats]
      puma_worker_stats = stats_collection[:puma_worker_stats]
      gateway_instances = stats_collection[:gateway_instances]
      sidekiq_stats = stats_collection[:sidekiq_stats]

      columns do |column|
        column do
          panel "Puma" do
            ul do
              li do
                b "Workers: " + puma_stats['workers'].to_s
              end

              li do
                b "Old workers: " + puma_stats['old_workers'].to_s
              end

              li do
                puma_workers_total = puma_worker_stats.map{|worker| worker['max_threads']}.sum
                puma_workers_active = puma_workers_total - puma_worker_stats.map{|worker| worker['pool_capacity']}.sum
                strong "Processes (" + puma_workers_active.to_s + "/" + puma_workers_total.to_s + ")"

                ul do
                  puma_worker_stats.each do |worker|
                    li do
                      span do
                        strong worker['index'].to_s + ":"
                        span "load " + (worker['max_threads'] - worker['pool_capacity']).to_s + "/" + worker['max_threads'].to_s
                        span "pinged: " + (Time.now - DateTime.parse(worker['last_checkin'])).to_i.to_s + "s ago"
                      end
                    end
                  end
                end
              end
            end
          end
        end

        column do
          panel "Sidekiq" do
            ul do
              li do
                strong "Retries: " + sidekiq_stats.retry_size.to_s
              end

              li do
                strong "Queues: "
                ul do
                  sidekiq_stats.queues.each do |name, que|
                    li do
                      strong name
                      Event.log_and_go do
                        (span que[:size] + " latency " + que[:latency]) if que.is_a? Array # It seems that this is just Integer, we should decide what to do with it
                      end
                    end
                  end
                end
              end

              li do
                strong "Processes: "
                ul do
                  Event.log_and_go do
                    if sidekiq_stats.processed != 0 && !(sidekiq_stats.processed.is_a? Integer)
                      sidekiq_stats.processed.each do |p|
                        li do
                          "#{p[:tag]} active/busy: #{p[:concurrency]}/#{p[:busy]}"
                        end
                      end
                    end
                  end
                end
              end
            end
          end
        end

        column do
          panel "Gateway instances" do
            if gateway_instances.empty?
              b "No gateway connections, check if gateway instance is running."
            end
            gateway_instances.each do |instance, status, errors|
              ul do
                if status == "NOK"
                  h4 link_to(instance, "/admin/puma_stats/#{instance}") + " - #{status}: - #{errors.keys.join(', ')}"
                else
                  h4 link_to(instance, "/admin/puma_stats/#{instance}") + " - #{status}"
                end
              end
            end
          end
        end
      end

      columns do
        panel "Recent events" do
          ul do
            Event.order('id desc').first(5).map do |event|
              li "#{event.created_at} #{link_to(event.error_class, admin_event_path(event)).html_safe}".html_safe
            end
          end
        end
      end
    end
  end
end
