"""Offline PyTorch + PEFT example, with a single projection and synthetic data."""
import torch
from torch import nn
from peft import LoraConfig, get_peft_model

torch.manual_seed(7)
base = nn.Sequential(nn.Linear(8, 6, bias=False))
config = LoraConfig(r=2, lora_alpha=2, target_modules=["0"], bias="none")
model = get_peft_model(base, config)
trainable = [p for p in model.parameters() if p.requires_grad]
assert sum(p.numel() for p in trainable) == 2 * (8 + 6)

x = torch.eye(8)
target = torch.ones(8, 6)
optimizer = torch.optim.AdamW(trainable, lr=0.01)
model.train()
before = model(x).detach().clone()
optimizer.zero_grad()
loss = nn.functional.mse_loss(model(x), target)
loss.backward()
optimizer.step()

model.eval()
with torch.no_grad():
    adapted = model(x)
    assert not torch.allclose(before, adapted)
    merged = model.merge_and_unload()
    torch.testing.assert_close(merged(x), adapted, rtol=1e-5, atol=1e-6)
print("adapter update and merge OK")
