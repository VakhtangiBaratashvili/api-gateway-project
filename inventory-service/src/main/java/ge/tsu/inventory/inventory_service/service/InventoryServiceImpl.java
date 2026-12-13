package ge.tsu.inventory.inventory_service.service;

import ge.tsu.inventory.inventory_service.dto.InventoryItemResponse;
import ge.tsu.inventory.inventory_service.dto.UpdateStockRequest;
import ge.tsu.inventory.inventory_service.entity.InventoryItem;
import ge.tsu.inventory.inventory_service.exception.InventoryItemNotFoundException;
import ge.tsu.inventory.inventory_service.repository.InventoryItemRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Sort;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class InventoryServiceImpl implements InventoryService {

    private final InventoryItemRepository inventoryItemRepository;

    @Override
    public List<InventoryItemResponse> findAll() {
        return inventoryItemRepository.findAll(Sort.by("sku")).stream()
                .map(InventoryItemResponse::from)
                .toList();
    }

    @Override
    public InventoryItemResponse findBySku(String sku) {
        return InventoryItemResponse.from(getItem(sku));
    }

    @Override
    @Transactional
    public InventoryItemResponse updateStock(String sku, UpdateStockRequest request) {
        InventoryItem item = getItem(sku);
        item.setQuantity(request.quantity());
        return InventoryItemResponse.from(inventoryItemRepository.saveAndFlush(item));
    }

    private InventoryItem getItem(String sku) {
        return inventoryItemRepository.findById(sku)
                .orElseThrow(() -> new InventoryItemNotFoundException(sku));
    }
}
