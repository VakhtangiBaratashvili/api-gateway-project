package ge.tsu.inventory.inventory_service.controller;

import ge.tsu.inventory.inventory_service.dto.ApiResponse;
import ge.tsu.inventory.inventory_service.dto.InventoryItemResponse;
import ge.tsu.inventory.inventory_service.dto.UpdateStockRequest;
import ge.tsu.inventory.inventory_service.service.InventoryService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/inventory")
@RequiredArgsConstructor
public class InventoryController {

    private final InventoryService inventoryService;

    @GetMapping
    public ApiResponse<List<InventoryItemResponse>> getAll() {
        return ApiResponse.of(inventoryService.findAll());
    }

    @GetMapping("/{sku}")
    public ApiResponse<InventoryItemResponse> getBySku(@PathVariable String sku) {
        return ApiResponse.of(inventoryService.findBySku(sku));
    }

    @PutMapping("/{sku}")
    public ApiResponse<InventoryItemResponse> updateStock(@PathVariable String sku,
                                                          @Valid @RequestBody UpdateStockRequest request) {
        return ApiResponse.of(inventoryService.updateStock(sku, request));
    }
}
