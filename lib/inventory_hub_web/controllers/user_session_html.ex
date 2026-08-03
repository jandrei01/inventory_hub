defmodule InventoryHubWeb.UserSessionHTML do
  use InventoryHubWeb, :html

  embed_templates "user_session_html/*"

  defp local_mail_adapter? do
    Application.get_env(:inventory_hub, InventoryHub.Mailer)[:adapter] == Swoosh.Adapters.Local
  end
end
