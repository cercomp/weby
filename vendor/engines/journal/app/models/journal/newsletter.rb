module Journal
  class Newsletter < Journal::ApplicationRecord
    validates :email, presence: true, length: { maximum: Weby::FormGuard::MAX_EMAIL_LENGTH }
    validate :valid_single_email

    scope :by_site, ->(id) {
      where(['confirm = ? AND site_id = ?', true, id]) 
    }

    def valid_single_email
      return if email.blank?

      errors.add(:email, :invalid) unless Weby::FormGuard.valid_single_email?(email)
    end

    scope :show_emails, ->(id) {
      (by_site(id).map &:email).join("; ")
    }

    scope :selected_emails, ->(ids) {
      result = ""
      Journal::Newsletter.order('email').find(ids.split(",").map(&:to_i)).each do |reg|
        result << reg.email+ "; "
      end
      return result
    }
  end
end
