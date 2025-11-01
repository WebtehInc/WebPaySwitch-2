class CsvSettingsParser
  include Functional

  def call text
    text.
      # split by OS-agnostic new-lines
      split(/\r{0,1}\n/).
      # eliminate whatever is after a # sign so we can comment stuff
      map{|line| line.gsub(/#.*/, '')}.
      # eliminate any trailing whitespace
      map{|line| line.gsub(/[ \t]*$/, '')}.
      # skip empty lines
      filter { |line| !line.empty? }.
      # split the lines into fields
      map{|line| line.split(/,[ \t]*/)}
  end
end
