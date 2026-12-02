require 'app/models/pod'

module Pod
  module TrunkApp
    class Owner < Sequel::Model
      self.dataset = :owners

      plugin :timestamps

      many_to_many :pods

      def self.find_by_email(email)
        first(:email => normalize_email(email))
      end

      def self.normalize_email(email)
        email.to_s.strip.downcase
      end

      def public_attributes
        attributes = { 'created_at' => created_at, 'email' => email }
        attributes['name'] = name if name
        attributes
      end

      def to_json(*a)
        public_attributes.to_json(*a)
      end
    end
  end
end
