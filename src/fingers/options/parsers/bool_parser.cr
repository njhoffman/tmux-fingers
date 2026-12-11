module Fingers::Options::Parsers::BoolParser
  def parse(value : String, _option_name : String) : Bool
    TRUE.includes?(value.downcase)
  end

  def valid?(value : String) : Tuple(Bool, String)
    if TRUE.includes?(value.downcase) || FALSE.includes?(value.downcase)
      { true, "ok" }
    else
      { false, "Invalid value '#{value}'. Possible values are: on, off, 1, 0" }
    end
  end

  # as tmux takes them
  TRUE  = {"1", "on", "yes", "true"}
  FALSE = {"0", "off", "no", "false", ""}
end
