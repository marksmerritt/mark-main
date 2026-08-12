class SharedNotesController < ApplicationController
  layout "shared"

  # Shared links are public by design.
  skip_before_action :authenticate_app_password

  def show
    @note = NotesApiClient.new(nil).shared_note(params[:shared_token])

    if @note.nil? || @note["error"]
      render :not_found, status: :not_found
    end
  end
end
