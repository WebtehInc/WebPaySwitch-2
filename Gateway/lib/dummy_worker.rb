class DummyWorker
  include Functional
  include Backgroundable

  def call options = {}
    puts "DummyWorker running with options #{options}"
    sleep 5
    puts "DummyWorker done"
  end

end
