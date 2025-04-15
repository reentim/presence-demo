json.extract! job_listing, :id, :name, :description, :created_at, :updated_at
json.url job_listing_url(job_listing, format: :json)
