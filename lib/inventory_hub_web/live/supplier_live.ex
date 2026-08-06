defmodule InventoryHubWeb.SupplierLive do
  use InventoryHubWeb, :live_view

  alias InventoryHub.Inventory
  alias InventoryHub.Inventory.Supplier

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Suppliers")
     |> assign(:search, "")
     |> assign(:suppliers, Inventory.list_suppliers())
     |> assign(:form, nil)
     |> assign(:editing, nil)}
  end

  @impl true
  def handle_event("search", %{"search" => search}, socket) do
    suppliers = Inventory.list_suppliers(search: search)
    {:noreply, assign(socket, search: search, suppliers: suppliers)}
  end

  def handle_event("new", _, socket) do
    changeset = Inventory.change_supplier(%Supplier{})
    {:noreply, assign(socket, form: to_form(changeset), editing: :new)}
  end

  def handle_event("edit", %{"id" => id}, socket) do
    supplier = Inventory.get_supplier!(id)
    changeset = Inventory.change_supplier(supplier)
    {:noreply, assign(socket, form: to_form(changeset), editing: supplier)}
  end

  def handle_event("cancel", _, socket) do
    {:noreply, assign(socket, form: nil, editing: nil)}
  end

  def handle_event("validate", %{"supplier" => params}, socket) do
    supplier = if socket.assigns.editing == :new, do: %Supplier{}, else: socket.assigns.editing

    changeset =
      Inventory.change_supplier(supplier, params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, form: to_form(changeset))}
  end

  def handle_event("save", %{"supplier" => params}, socket) do
    case socket.assigns.editing do
      :new ->
        case Inventory.create_supplier(params) do
          {:ok, _} ->
            {:noreply,
             socket
             |> put_flash(:info, "Supplier created.")
             |> assign(:suppliers, Inventory.list_suppliers(search: socket.assigns.search))
             |> assign(:form, nil)
             |> assign(:editing, nil)}

          {:error, changeset} ->
            {:noreply, assign(socket, form: to_form(changeset))}
        end

      supplier ->
        case Inventory.update_supplier(supplier, params) do
          {:ok, _} ->
            {:noreply,
             socket
             |> put_flash(:info, "Supplier updated.")
             |> assign(:suppliers, Inventory.list_suppliers(search: socket.assigns.search))
             |> assign(:form, nil)
             |> assign(:editing, nil)}

          {:error, changeset} ->
            {:noreply, assign(socket, form: to_form(changeset))}
        end
    end
  end

  def handle_event("delete", %{"id" => id}, socket) do
    if socket.assigns.current_scope.user.role != "super_admin" do
      {:noreply, put_flash(socket, :error, "Only Super Admin can delete suppliers.")}
    else
      supplier = Inventory.get_supplier!(id)

      case Inventory.delete_supplier(supplier) do
        {:ok, _} ->
          {:noreply,
           socket
           |> put_flash(:info, "Supplier deleted.")
           |> assign(:suppliers, Inventory.list_suppliers(search: socket.assigns.search))}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Cannot delete supplier with associated products.")}
      end
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6">
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
          <h1 class="text-3xl font-bold">Suppliers</h1>
          <button class="btn btn-primary" phx-click="new">
            <.icon name="hero-plus" class="size-5" /> Add Supplier
          </button>
        </div>

        <form phx-change="search" class="form-control">
          <input
            type="text"
            name="search"
            value={@search}
            placeholder="Search suppliers..."
            class="input input-bordered w-full max-w-md"
            phx-debounce="300"
          />
        </form>

        <.modal :if={@form} id="supplier-modal" show on_cancel={JS.push("cancel")}>
          <h3 class="text-lg font-bold mb-4">
            {if @editing == :new, do: "New Supplier", else: "Edit Supplier"}
          </h3>
          <.form for={@form} phx-change="validate" phx-submit="save" class="space-y-4">
            <.input field={@form[:name]} label="Name" required />
            <.input field={@form[:contact_person]} label="Contact Person" />
            <.input field={@form[:email]} label="Email" type="email" />
            <.input field={@form[:phone]} label="Phone" />
            <.input field={@form[:address]} label="Address" type="textarea" />
            <div class="flex justify-end gap-2 mt-6">
              <button type="button" class="btn btn-ghost" phx-click="cancel">Cancel</button>
              <button type="submit" class="btn btn-primary" phx-disable-with="Saving...">
                Save
              </button>
            </div>
          </.form>
        </.modal>

        <div class="overflow-x-auto">
          <table class="table">
            <thead>
              <tr>
                <th>Name</th>
                <th>Contact Person</th>
                <th>Email</th>
                <th>Phone</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              <tr :if={Enum.empty?(@suppliers)}>
                <td colspan="5" class="text-center text-base-content/60 py-8">
                  No suppliers found. Click "Add Supplier" to create one.
                </td>
              </tr>
              <tr :for={supplier <- @suppliers} class="hover">
                <td class="font-medium">{supplier.name}</td>
                <td>{supplier.contact_person}</td>
                <td>{supplier.email}</td>
                <td>{supplier.phone}</td>
                <td>
                  <div class="flex gap-1">
                    <button class="btn btn-ghost btn-sm" phx-click="edit" phx-value-id={supplier.id}>
                      <.icon name="hero-pencil-square-micro" class="size-4" />
                    </button>
                    <button
                      :if={@current_scope.user.role == "super_admin"}
                      class="btn btn-ghost btn-sm text-error"
                      phx-click="delete"
                      phx-value-id={supplier.id}
                      data-confirm="Are you sure you want to delete this supplier?"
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
