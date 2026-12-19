class ApplicationJob < ActiveJob::Base
  self.enqueue_after_transaction_commit = :always

  discard_on ActiveJob::DeserializationError
end
