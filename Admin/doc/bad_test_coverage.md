#Bad test coverage

###CSV Streaming

Note that csv streaming defined in app/controllers/concerns/csv_streamable.rb might fall back to "normal" response delivery (in one block, not streaming) that we may not notice during ie an upgrade.
Please check manually if csv download for transactions and transaction archives is being streamed.