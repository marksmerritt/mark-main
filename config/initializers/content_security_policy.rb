# Be sure to restart your server when you modify this file.

# Define an application-wide content security policy.
# See the Securing Rails Applications Guide for more information:
# https://guides.rubyonrails.org/security.html#content-security-policy

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src     :self
    policy.font_src        :self, :data, "https://fonts.gstatic.com"
    policy.img_src         :self, :data, :https
    policy.object_src      :none
    policy.base_uri        :self
    policy.frame_ancestors :none
    policy.form_action     :self
    # Inline <script> and inline style attributes are used throughout the views,
    # so they cannot be nonce-only yet.
    policy.script_src      :self, :unsafe_inline
    policy.style_src       :self, :unsafe_inline, "https://fonts.googleapis.com"
    policy.connect_src     :self
  end
end
