defmodule InventoryHubWeb.StockInLive do
  use InventoryHubWeb, :live_view

  alias InventoryHub.Inventory
  alias InventoryHub.Inventory.StockMovement

  @impl true
  def mount(_params, _session, socket) do
    products = Inventory.list_products()
    movements = Inventory.list_stock_movements(type: "in")
    changeset = Inventory.change_stock_movement(%StockMovement{})

    {:ok,
     socket
     |> assign(:page_title, "Stock In")
     |> assign(:products, products)
     |> assign(:movements, movements)
     |> assign(:form, to_form(changeset))}
  end

  @impl true
  def handle_event("validate", %{"stock_movement" => params}, socket) do
    changeset =
      Inventory.change_stock_movement(%StockMovement{}, params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, form: to_form(changeset))}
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

      case Inventory.stock_in(product, params, socket.assigns.current_scope.user) do
        {:ok, _movement} ->
          changeset = Inventory.change_stock_movement(%StockMovement{})

          {:noreply,
           socket
           |> put_flash(:info, "Stock received for #{product.name}.")
           |> assign(:movements, Inventory.list_stock_movements(type: "in"))
           |> assign(:products, Inventory.list_products())
           |> assign(:form, to_form(changeset))}

        {:error, changeset} ->
          {:noreply, assign(socket, form: to_form(changeset))}
      end
    end
  end

  defp product_options(products) do
    [{"-- Select Product --", ""}] ++ Enum.map(products, &{"#{&1.name} (#{&1.sku})", &1.id})
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6">
        <h1 class="text-3xl font-bold">
          <.icon name="hero-arrow-down-tray" class="size-8" /> Stock In
        </h1>

        <!-- Stock In Form -->
        <div class="card bg-base-200 shadow">
          <div class="card-body">
            <h2 class="card-title">Receive Stock</h2>
            <.form for={@form} phx-change="validate" phx-submit="save" class="space-y-4">
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <.input
                  field={@form[:product_id]}
                  label="Product"
                  type="select"
                  options={product_options(@products)}
                  required
                />
                <.input field={@form[:quantity]} label="Quantity" type="number" min="1" required />
              </div>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <.input field={@form[:reference]} label="Reference (PO#, Invoice#)" />
                <.input field={@form[:notes]} label="Notes" />
              </div>
              <div class="flex justify-end">
                <button type="submit" class="btn btn-success" phx-disable-with="Processing...">
                  <.icon name="hero-arrow-down-tray" class="size-5" /> Receive Stock
                </button>
              </div>
            </.form>
          </div>
        </div>

        <!-- Recent Stock In -->
        <div class="card bg-base-200 shadow">
          <div class="card-body">
            <h2 class="card-title">Recent Stock In</h2>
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
                      No stock in records yet.
                    </td>
                  </tr>
                  <tr :for={m <- @movements} class="hover">
                    <td class="text-sm">{Calendar.strftime(m.inserted_at, "%b %d, %Y %H:%M")}</td>
                    <td class="font-medium">{m.product.name}</td>
                    <td><span class="badge badge-success">+{m.quantity}</span></td>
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
