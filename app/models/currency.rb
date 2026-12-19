# Поддерживаемые валюты и число знаков после запятой.
module Currency
  EXPONENTS = { "BRL" => 2, "USDT" => 6 }.freeze
  CODES = EXPONENTS.keys.freeze

  module_function

  def to_decimal_string(minor, code)
    exponent = EXPONENTS.fetch(code)
    format("%.#{exponent}f", BigDecimal(minor) / (10**exponent))
  end

  # nil, если строка не число или точнее, чем позволяет валюта.
  def to_minor(decimal, code)
    value = BigDecimal(decimal.to_s) * (10**EXPONENTS.fetch(code))
    value.frac.zero? ? value.to_i : nil
  rescue ArgumentError
    nil
  end
end
