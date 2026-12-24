class CreateErrorLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :error_logs do |t|
      t.string :error_code, null: false
      t.string :request_id
      t.integer :site_id
      t.integer :user_id
      t.string :exception_class, null: false
      t.text :message
      t.text :backtrace
      t.string :http_method
      t.text :url
      t.text :params
      t.string :ip_address
      t.text :user_agent
      t.string :hostname
      t.datetime :created_at, null: false
    end

    add_index :error_logs, :error_code, unique: true
    add_index :error_logs, :request_id
    add_index :error_logs, :site_id
    add_index :error_logs, :user_id
    add_index :error_logs, :exception_class
    add_index :error_logs, :created_at
  end
end
