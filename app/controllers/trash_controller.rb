class TrashController < ApplicationController
  before_action :require_notes_connection

  def index
    result = notes_client.trash
    @notes = result.is_a?(Array) ? result : (result["notes"] || [])
  end

  def restore
    result = notes_client.restore_note(params[:id])
    if api_error?(result)
      redirect_to trash_index_path, alert: api_error_message(result)
    else
      redirect_to trash_index_path, notice: "Note restored."
    end
  end

  def empty
    notes_client.empty_trash
    redirect_to trash_index_path, notice: "Trash emptied."
  end
end
