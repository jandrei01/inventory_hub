defmodule InventoryHubWeb.ProductLive do
  use InventoryHubWeb, :live_view

  alias InventoryHub.Inventory
  alias InventoryHub.Inventory.Product

  @impl true
  def mount(_params, _session, socket) do
    categories = Inventory.list_categories()
    suppliers = Inventory.list_suppliers()

    {:ok,
     socket
     |> assign(:page_title, "Products")
     |> assign(:search, "")
     |> assign(:filter_category, "")
     |> assign(:filter_supplier, "")
     |> assign(:categories, categories)
     |> assign(:suppliers, suppliers)
     |> assign(:products, Inventory.list_products())
     |> assign(:form, nil)
     |> assign(:editing, nil)}
  end

  @impl true
  def handle_event("search", %{"search" => search}, socket) do
    products = fetch_products(socket.assigns, search: search)
    {:noreply, assign(socket, search: search, products: products)}
  end

  def handle_event("filter", params, socket) do
    category_id = params["category_id"] || ""
    supplier_id = params["supplier_id"] || ""

    products =
      fetch_products(socket.assigns,
        category_id: category_id,
        supplier_id: supplier_id
      )

    {:noreply,
     assign(socket,
       filter_category: category_id,
       filter_supplier: supplier_id,
       products: products
     )}
  end

  def handle_event("new", _, socket) do
    changeset = Inventory.change_product(%Product{})
    {:noreply, assign(socket, form: to_form(changeset), editing: :new)}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    product = Inventory.get_product!(id)
    changeset = Inventory.change_product(product)
    {:noreply, assign(socket, form: to_form(changeset), editing: product)}
  end

  def handle_event("cancel", _, socket) do
    {:noreply, assign(socket, form: nil, editing: nil)}
  end

  def handle_event("validate", %{"product" => params}, socket) do
    product = if socket.assigns.editing == :new, do: %Product{}, else: socket.assigns.editing

    changeset =
      Inventory.change_product(product, params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, form: to_form(changeset))}
  end

  def handle_event("save", %{"product" => params}, socket) do
    case socket.assigns.editing do
      :new ->
        case Inventory.create_product(params) do
          {:ok, _} ->
            {:noreply,
             socket
             |> put_flash(:info, "Product created.")
             |> assign(:products, fetch_products(socket.assigns))
             |> assign(:form, nil)
             |> assign(:editing, nil)}

          {:error, changeset} ->
            {:noreply, assign(socket, form: to_form(changeset))}
        end

      product ->
        case Inventory.update_product(product, params) do
          {:ok, _} ->
            {:noreply,
             socket
             |> put_flash(:info, "Product updated.")
             |> assign(:products, fetch_products(socket.assigns))
             |> assign(:form, nil)
             |> assign(:editing, nil)}

          {:error, changeset} ->
            {:noreply, assign(socket, form: to_form(changeset))}
        end
    end
  end

  def handle_event("delete", %{"id" => id}, socket) do
    if socket.assigns.current_scope.user.role != "super_admin" do
      {:noreply, put_flash(socket, :error, "Only Super Admin can delete products.")}
    else
      product = Inventory.get_product!(id)

      case Inventory.delete_product(product) do
        {:ok, _} ->
          {:noreply,
           socket
           |> put_flash(:info, "Product deleted.")
           |> assign(:products, fetch_products(socket.assigns))}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Cannot delete product with stock movements.")}
      end
    end
  end

  def handle_event("export_csv", _, socket) do
    csv = Inventory.products_to_csv()
    {:noreply, push_event(socket, "download", %{content: csv, filename: "products.csv"})}
  end

  defp fetch_products(assigns, overrides \\ []) do
    opts = [
      search: Keyword.get(overrides, :search, assigns.search),
      category_id: Keyword.get(overrides, :category_id, assigns.filter_category),
      supplier_id: Keyword.get(overrides, :supplier_id, assigns.filter_supplier)
    ]

    Inventory.list_products(opts)
  end

  defp category_options(categories) do
    [{"All Categories", ""}] ++ Enum.map(categories, &{&1.name, &1.id})
  end

  defp supplier_options(suppliers) do
    [{"All Suppliers", ""}] ++ Enum.map(suppliers, &{&1.name, &1.id})
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6" id="products-page" phx-hook="Download">
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
          <h1 class="text-3xl font-bold">Products</h1>
          <div class="flex gap-2">
            <button class="btn btn-outline btn-sm" phx-click="export_csv">
              <.icon name="hero-arrow-down-tray-micro" class="size-4" /> Export CSV
            </button>
            <button class="btn btn-primary" phx-click="new">
              <.icon name="hero-plus" class="size-5" /> Add Product
            </button>
          </div>
        </div>

        <!-- Search & Filters -->
        <div class="flex flex-col sm:flex-row gap-4">
          <form phx-change="search" class="flex-1">
            <input
              type="text"
              name="search"
              value={@search}
              placeholder="Search products..."
              class="input input-bordered w-full"
              phx-debounce="300"
            />
          </form>
          <form phx-change="filter" class="flex gap-2">
            <select name="category_id" class="select select-bordered">
              {Phoenix.HTML.Form.options_for_select(category_options(@categories), @filter_category)}
            </select>
            <select name="supplier_id" class="select select-bordered">
              {Phoenix.HTML.Form.options_for_select(supplier_options(@suppliers), @filter_supplier)}
            </select>
          </form>
        </div>

        <!-- Product Form Modal -->
        <.modal :if={@form} id="product-modal" show on_cancel={JS.push("cancel")}>
          <h3 class="text-lg font-bold mb-4">
            {if @editing == :new, do: "New Product", else: "Edit Product"}
          </h3>
          <.form for={@form} phx-change="validate" phx-submit="save" class="space-y-4">
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <.input field={@form[:name]} label="Name" required />
              <.input field={@form[:sku]} label="SKU" required />
            </div>
            <.input field={@form[:description]} label="Description" type="textarea" />
            <div class="grid grid-cols-1 sm:grid-cols-3 gap-4">
              <.input field={@form[:unit_price]} label="Unit Price (₱)" type="number" step="0.01" required />
              <.input field={@form[:quantity]} label="Quantity" type="number" />
              <.input field={@form[:reorder_level]} label="Reorder Level" type="number" />
            </div>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
              <.input
                field={@form[:category_id]}
                label="Category"
                type="select"
                options={[{"-- Select --", ""} | Enum.map(@categories, &{&1.name, &1.id})]  }
              />
              <.input
                field={@form[:supplier_id]}
                label="Supplier"
                type="select"
                options={[{"-- Select --", ""} | Enum.map(@suppliers, &{&1.name, &1.id})]}
              />
            </div>
            <div class="flex justify-end gap-2 mt-6">
              <button type="button" class="btn btn-ghost" phx-click="cancel">Cancel</button>
              <button type="submit" class="btn btn-primary" phx-disable-with="Saving...">
                Save
              </button>
            </div>
          </.form>
        </.modal>

        <!-- Products Table -->
        <div class="overflow-x-auto">
          <table class="table">
            <thead>
              <tr>
                <th>SKU</th>
                <th>Name</th>
                <th>Category</th>
                <th>Supplier</th>
                <th>Price</th>
                <th>Stock</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              <tr :if={Enum.empty?(@products)}>
                <td colspan="7" class="text-center text-base-content/60 py-8">
                  No products found. Click "Add Product" to create one.
                </td>
              </tr>
              <tr :for={product <- @products} class="hover">
                <td><code class="text-sm">{product.sku}</code></td>
                <td class="font-medium">{product.name}</td>
                <td>{if product.category, do: product.category.name, else: "-"}</td>
                <td>{if product.supplier, do: product.supplier.name, else: "-"}</td>
                <td>₱{Decimal.to_string(product.unit_price)}</td>
                <td>
                  <span class={[
                    "badge",
                    product.quantity <= product.reorder_level && "badge-error",
                    product.quantity > product.reorder_level && "badge-success"
                  ]}>
                    {product.quantity}
                  </span>
                </td>
                <td>
                  <div class="flex gap-1">
                    <button class="btn btn-ghost btn-sm" phx-click="edit" phx-value-id={product.id}>
                      <.icon name="hero-pencil-square-micro" class="size-4" />
                    </button>
                    <button
                      :if={@current_scope.user.role == "super_admin"}
                      class="btn btn-ghost btn-sm text-error"
                      phx-click="delete"
                      phx-value-id={product.id}
                      data-confirm="Delete this product?"
                    >
                      <.icon name="hero-trash-micro" class="size-4" />
                    </button>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
