defmodule InventoryHubWeb.StockOutLive do
  use InventoryHubWeb, :live_view

  alias InventoryHub.Inventory
  alias InventoryHub.Inventory.StockMovement

  @impl true
  def mount(_params, _session, socket) do
    if socket.assigns.current_scope.user.role != "super_admin" do
      {:ok,
       socket
       |> put_flash(:error, "Only Super Admin can access Stock Out.")
       |> redirect(to: ~p"/dashboard")}
    else
      products = Inventory.list_products()
      movements = Inventory.list_stock_movements(type: "out")
      changeset = Inventory.change_stock_movement(%StockMovement{})

      {:ok,
       socket
       |> assign(:page_title, "Stock Out")
       |> assign(:products, products)
       |> assign(:movements, movements)
       |> assign(:selected_product, nil)
       |> assign(:form, to_form(changeset))}
    end
  end

  @impl true
  def handle_event("validate", %{"stock_movement" => params}, socket) do
    changeset =
      Inventory.change_stock_movement(%StockMovement{}, params)
      |> Map.put(:action, :validate)

    selected =
      if params["product_id"] != "" do
        Enum.find(socket.assigns.products, &(&1.id == params["product_id"]))
      end

    {:noreply, assign(socket, form: to_form(changeset), selected_product: selected)}
  end

  def handle_event("save", %{"stock_movement" => params}, socket) do
    product_id = params["product_id"]

    if product_id == "" or is_nil(product_id) do
      changeset =
        Inventory.change_stock_movement(%StockMovement{}, params)
        |> Ecto.Changeset.add_error(:product_id, "is required")
        |> Map.put(:action, :validate)

      {:noreply, assign(socket, form: to_form(changeset))}
    else
      product = Inventory.get_product!(product_id)

      case Inventory.stock_out(product, params, socket.assigns.current_scope.user) do
        {:ok, _movement} ->
          changeset = Inventory.change_stock_movement(%StockMovement{})

          {:noreply,
           socket
           |> put_flash(:info, "Stock dispatched from #{product.name}.")
           |> assign(:movements, Inventory.list_stock_movements(type: "out"))
           |> assign(:products, Inventory.list_products())
           |> assign(:selected_product, nil)
           |> assign(:form, to_form(changeset))}

        {:error, changeset} ->
          {:noreply, assign(socket, form: to_form(changeset))}
      end
    end
  end

  defp product_options(products) do
    [{"-- Select Product --", ""}] ++
      Enum.map(products, &{"#{&1.name} (#{&1.sku}) - Stock: #{&1.quantity}", &1.id})
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6">
        <h1 class="text-3xl font-bold">
          <.icon name="hero-arrow-up-tray" class="size-8" /> Stock Out
        </h1>

        <div class="card bg-base-200 shadow">
          <div class="card-body">
            <h2 class="card-title">Dispatch Stock</h2>

            <%= if @selected_product do %>
              <div class="alert alert-info">
                <.icon name="hero-information-circle" class="size-5" />
                <span>Current stock for <strong>{@selected_product.name}</strong>: <strong>{@selected_product.quantity}</strong> units</span>
              </div>
            <% end %>

            <.form for={@form} phx-change="validate" phx-submit="save" class="space-y-4">
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <.input
                  field={@form[:product_id]}
                  label="Product"
                  type="select"
                  options={product_options(@products)}
                  required
                />
                <.input
                  field={@form[:quantity]}
                  label="Quantity"
                  type="number"
                  min="1"
                  max={if @selected_product, do: @selected_product.quantity}
                  required
                />
              </div>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <.input field={@form[:reference]} label="Reference (SO#, Ticket#)" />
                <.input field={@form[:notes]} label="Notes" />
              </div>
              <div class="flex justify-end">
                <button type="submit" class="btn btn-warning" phx-disable-with="Processing...">
                  <.icon name="hero-arrow-up-tray" class="size-5" /> Dispatch Stock
                </button>
              </div>
            </.form>
          </div>
        </div>

        <div class="card bg-base-200 shadow">
          <div class="card-body">
            <h2 class="card-title">Recent Stock Out</h2>
            <div class="overflow-x-auto">
              <table class="table">
                <thead>
                  <tr>
                    <th>Date</th>
                    <th>Product</th>
                    <th>Quantity</th>
                    <th>Reference</th>
                    <th>Notes</th>
                    <th>By</th>
                  </tr>
                </thead>
                <tbody>
                  <tr :if={Enum.empty?(@movements)}>
                    <td colspan="6" class="text-center text-base-content/60 py-8">
                      No stock out records yet.
                    </td>
                  </tr>
                  <tr :for={m <- @movements} class="hover">
                    <td class="text-sm">{Calendar.strftime(m.inserted_at, "%b %d, %Y %H:%M")}</td>
                    <td class="font-medium">{m.product.name}</td>
                    <td><span class="badge badge-warning">-{m.quantity}</span></td>
                    <td>{m.reference || "-"}</td>
                    <td class="max-w-xs truncate">{m.notes || "-"}</td>
                    <td class="text-sm">{if m.user, do: m.user.email, else: "-"}</td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
