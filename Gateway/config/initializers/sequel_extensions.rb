class Sequel::Model

  def self.delegate_attributes *attrs
    if attrs.last.is_a?(Hash)
      options = attrs.pop
    else
      options = {}
    end

    attrs.each do |attr|
      delegate attr, options
      delegate "#{attr}=", options
    end
  end

  def self.ping
    db["select 1;"]
  end

  def self.next_pk
    db["select nextval('#{table_name}_id_seq')"].first[:nextval].to_i
  end

  # if record is not persisted this will eager-fetch the primary key column, if
  # it's persisted (or more accurately, primary key is already set), this will
  # echo the primary key value
  def prefetch_pk!
    primary_key = self.send "#{self.class.primary_key}"

    if primary_key.present?
      primary_key
    else
      self.send "#{self.class.primary_key}=", self.class.next_pk
    end
  end


  private

  def call_and_reload
    rv = yield
    reload
    rv
  end

end
