Rails.application.config.filter_parameters += %i[
  passw secret token _key crypt salt certificate email destination authorization signature
]
