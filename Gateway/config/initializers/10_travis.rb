if InfoSwitch.travis? or InfoSwitch.env == :production

  class Binding
    def pry
      raise "You forgot to disable binding.pry!"
    end
  end

end
