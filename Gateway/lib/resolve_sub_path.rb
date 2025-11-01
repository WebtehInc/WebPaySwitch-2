class ResolveSubPath
  extend ClassFunctional
  include ValidationRaisable

  def self.call root, path, options = {}
    root = root.to_s
    path = path.to_s

    act_root_path = File.join(root, path)

    begin
      exp_root_path = File.realpath(File.join(root, path), act_root_path)
      validation_error('403/Restricted file, this attempt has been logged') if !exp_root_path.start_with?(act_root_path)
    rescue Errno::ENOENT
      return nil
    end

    exp_root_path
  end
end
