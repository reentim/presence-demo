require 'connection_pool'
require 'redis'

module AppRedis
  # Pool size: Adjust based on expected concurrency (Puma workers/threads + Action Cable connections)
  # Timeout: How many seconds to wait for a connection if the pool is exhausted
  POOL_SIZE = ENV.fetch('REDIS_POOL_SIZE', 5).to_i
  TIMEOUT = ENV.fetch('REDIS_POOL_TIMEOUT', 5).to_i

  APP_REDIS_DB = ENV.fetch('REDIS_APP_DB', 0).to_i
  BASE_REDIS_URL = ENV.fetch('REDIS_URL', 'redis://localhost:6379')
  APP_REDIS_URL = "#{BASE_REDIS_URL}/#{APP_REDIS_DB}"

  # Create the connection pool instance and store it in a constant
  POOL = ConnectionPool.new(SIZE: POOL_SIZE, TIMEOUT: TIMEOUT) do
    # This block is called by ConnectionPool to create new connections
    Redis.new(url: APP_REDIS_URL)
  end

  # Convenience method to check out a connection from the pool
  # Use this method in your application code
  def self.connection(&block)
    POOL.with(&block)
  end

  def self.setex(key, ttl, value)
    connection { |conn| conn.setex(key, ttl, value) }
  end

  def self.getdel(key)
    connection { |conn| conn.getdel(key) }
  end

  def self.del(key)
    connection { |conn| conn.del(key) }
  end
end

# Optional: Log the configuration on startup
Rails.logger.info "AppRedis initialized. URL: #{AppRedis::APP_REDIS_URL}, Pool Size: #{AppRedis::POOL_SIZE}, Timeout: #{AppRedis::TIMEOUT}"
