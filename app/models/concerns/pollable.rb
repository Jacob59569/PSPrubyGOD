# Запись, чей итог знает только провайдер: её надо опрашивать, пока не придёт финальный статус.
module Pollable
  extend ActiveSupport::Concern

  OPEN_STATUSES = %w[sent pending unknown].freeze
  FIRST_POLL_DELAY = 2.minutes
  MAX_POLL_DELAY = 1.hour

  included do
    scope :due_for_poll, -> { where(status: OPEN_STATUSES).where(next_poll_at: ..Time.current) }
    before_create { self.next_poll_at ||= FIRST_POLL_DELAY.from_now }
  end

  def open? = OPEN_STATUSES.include?(status)

  # Забирает запись в работу и сразу назначает следующий опрос: второй воркер её уже не возьмёт.
  def claim_poll
    with_lock do
      next false unless open? && next_poll_at&.past?

      delay = [FIRST_POLL_DELAY * (2**[poll_count, 10].min), MAX_POLL_DELAY].min
      update!(poll_count: poll_count + 1, next_poll_at: delay.from_now)
      true
    end
  end
end
