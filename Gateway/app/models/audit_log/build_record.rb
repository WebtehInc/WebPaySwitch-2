class AuditLog
  class BuildRecord
    extend ClassFunctional


    # belongs_to :versionable, polymorphic: true,
    #   foreign_key: :item_id, foreign_type: :item_type
    #
    # belongs_to :admin_user

    # create_table "versions", id: :serial, force: :cascade do |t|
    #   t.integer "admin_user_id"
    #   t.integer "merchant_id"
    #   t.integer "acquirer_id"
    #   t.string "item_type", null: false
    #   t.integer "item_id", null: false
    #   t.string "event", null: false
    #   t.string "whodunnit"
    #   t.json "object"
    #   t.json "object_changes"
    #   t.datetime "created_at"
    #   t.index ["acquirer_id"], name: "index_versions_on_acquirer_id"
    #   t.index ["admin_user_id"], name: "index_versions_on_admin_user_id"
    #   t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
    #   t.index ["merchant_id"], name: "index_versions_on_merchant_id"
    # end
    #
    #
    # {
    #   "id": 2490,
    #   "admin_user_id": 2,
    #   "merchant_id": 4,
    #   "acquirer_id": null,
    #   "item_type": "Terminal",
    #   "item_id": 62,
    #   "event": "update",
    #   "whodunnit": "2",
    #   "object": {
    #   "merchant_id": 4,
    #   "id": 62,
    #   "name": "Ivan N5 many many security",
    #   "tid": "",
    #   "mid": "",
    #   "status": "active",
    #   "load_balancer": "DummyBalancer",
    #   "default_acquirer_logid": "pbz-pos",
    #   "installment_options": "DummyInstallments",
    #   "attended": true,
    #   "location_indicator": "merchant",
    #   "debug": false,
    #   "authenticity_token": "b1eaaf8aca30cf59a0a3c72f64f8fbb7b90a91a533169b4139df4d66017db70a",
    #   "secret": "DmIkpoc4q7B60IWCahgyhA==",
    #   "tmk_kcv": "ec9d13",
    #   "tmk": "tmk_test:HJpZeqQmMKR1HsODUAnbnByaWXqkJjCk",
    #   "terminal_parameters": {
    #   "profile": "mercury-certification"
    # },
    #   "parameter_version_host": 28,
    #   "application_version": "Nexgo mPOS",
    #   "last_configure_terminal_at": "2019-11-25T14:39:48.163Z",
    #   "parameter_version_terminal": 28,
    #   "batch_id": 5,
    #   "created_at": "2019-06-14T08:35:57.789Z",
    #   "updated_at": "2019-11-25T14:39:48.163Z",
    #   "last_settlement_at": "2019-10-21T12:06:28.214Z"
    # },
    #   "object_changes": {
    #     "default_acquirer_logid": [
    #     "pbz-pos",
    #     "xml-sim"
    # ],
    #   "parameter_version_host": [
    #     28,
    #     29
    #   ],
    #   "updated_at": [
    #     "2019-11-25T14:39:48.163Z",
    #     "2019-11-25T13:54:08.062Z"
    #   ]
    # },
    #   "created_at": "2019-11-25 13:54:08 UTC"
    # }

    def self.call obj, options = {}
      merchant_id = obj.id if obj.is_a?(Merchant)
      acquirer_id = obj.id if obj.is_a?(Acquirer)

      merchant_id = obj.merchant_id if obj.respond_to?(:merchant_id)
      acquirer_id = obj.acquirer_id if obj.respond_to?(:acquirer_id)

      rv = {
        id: AuditLog.next_pk,
        merchant_id: merchant_id,
        acquirer_id: acquirer_id,
        item_type: obj.class.to_s,
        item_id: obj.prefetch_pk!,
        event: obj.new? ? 'created' : 'updated',
        object: obj.values,
        object_changes: build_object_changes(obj, options),
        whodunnit: options.delete(:whodunnit),
      }

      unless rv[:object_changes].any?
        return nil
      end

      rv
    end


    private

    def self.build_object_changes(obj, options)
      old_values = obj.this.first || {}
      new_values = obj.values

      except = options[:except] || []
      changed_columns = obj.changed_columns - except

      rv = changed_columns.inject({}) do |sum, arg|
        sum[arg] = [old_values[arg], new_values[arg]]
        sum
      end

      rv
    end

  end
end
