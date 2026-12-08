module Feedback
  class Message < Feedback::ApplicationRecord
    belongs_to :site

    has_and_belongs_to_many :groups, join_table: :feedback_messages_groups

    validates :name, :email, :subject, :message, presence: true
    validates :name, length: { maximum: 150 }
    validates :email, length: { maximum: Weby::FormGuard::MAX_EMAIL_LENGTH }
    validates :subject, length: { maximum: 200 }
    validates :message, length: { maximum: 10_000 }

    validate :valid_single_sender_email
    validate :at_least_one_group
    validate :groups_belong_to_site

    scope :name_or_subject_like, ->(text) {
      where('LOWER(name) like :text OR LOWER(subject) like :text',
            text: "#{text.try(:downcase)}%")
    }

    def valid_single_sender_email
      return if email.blank?

      unless Weby::FormGuard.valid_single_email?(email)
        errors.add(:email, :invalid)
      end
    end

    def at_least_one_group
      if site_id.present? && Group.where(site_id: site_id).exists? && groups.length < 1
        errors.add(:base, :need_at_least_one_group)
      end
    end

    def groups_belong_to_site
      return if site_id.blank? || groups.empty?

      if groups.any? { |g| g.site_id != site_id }
        errors.add(:groups, :invalid)
      end
    end

    def self.import(attrs, _options = {})
      return attrs.each { |attr| import attr } if attrs.is_a? Array

      attrs = attrs.dup
      attrs = attrs['message'] if attrs.key?('message') && !attrs.key?('name')

      attrs.except!('id', '@type', 'created_at', 'updated_at', 'site_id', 'type')

      self.create!(attrs)
    end
  end
end
