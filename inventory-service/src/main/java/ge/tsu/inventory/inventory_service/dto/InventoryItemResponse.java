package ge.tsu.inventory.inventory_service.dto;

import ge.tsu.inventory.inventory_service.entity.InventoryItem;

import java.time.Instant;

public record InventoryItemResponse(String sku, String name, int quantity, Instant updatedAt) {

    public static InventoryItemResponse from(InventoryItem item) {
        return new InventoryItemResponse(item.getSku(), item.getName(), item.getQuantity(), item.getUpdatedAt());
    }
}
