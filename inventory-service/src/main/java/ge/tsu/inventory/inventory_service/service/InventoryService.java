package ge.tsu.inventory.inventory_service.service;

import ge.tsu.inventory.inventory_service.dto.InventoryItemResponse;
import ge.tsu.inventory.inventory_service.dto.UpdateStockRequest;

import java.util.List;

public interface InventoryService {

    List<InventoryItemResponse> findAll();

    InventoryItemResponse findBySku(String sku);

    InventoryItemResponse updateStock(String sku, UpdateStockRequest request);
}
