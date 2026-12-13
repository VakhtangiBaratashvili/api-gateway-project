package ge.tsu.inventory.inventory_service.exception;

public class InventoryItemNotFoundException extends RuntimeException {

    public InventoryItemNotFoundException(String sku) {
        super("sku " + sku + " not found");
    }
}
