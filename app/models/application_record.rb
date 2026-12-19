class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # id у нас uuid, поэтому .first/.last сортируем по времени создания.
  self.implicit_order_column = "created_at"
end
