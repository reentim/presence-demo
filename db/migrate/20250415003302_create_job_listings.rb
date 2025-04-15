class CreateJobListings < ActiveRecord::Migration[8.0]
  def change
    create_table :job_listings do |t|
      t.string :name
      t.text :description

      t.timestamps
    end
  end
end
