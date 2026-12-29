class TrainingBooking < ApplicationRecord
  belongs_to :training_pass, optional: true
  belongs_to :training_session
  belongs_to :rider

  validates :rider_id, uniqueness: { scope: :training_session_id }
end
