class ApplicationController < ActionController::Base
  include PasswordProtected
  include ApiConnected

  allow_browser versions: :modern
end
