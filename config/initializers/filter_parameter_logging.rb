# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc,
  :address, :branch, :tax_id,
  :national_id, # Thai national ID: nothing asks for one now; kept in case it returns
  :amount, # sealed bid amounts must never reach the logs (docs/decision/bidding.md)
  :contact_channel, # a seller's phone or account name (docs/decision/product-onboarding.md)
  :full_name, :phone # the identity step (docs/specs/2026-11-29-rights-and-item-review-design.md)
]
