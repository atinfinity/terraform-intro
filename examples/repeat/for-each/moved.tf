moved {
  from = random_pet.server[0]
  to   = random_pet.server["web"]
}

moved {
  from = random_pet.server[1]
  to   = random_pet.server["batch"]
}

moved {
  from = random_pet.server[2]
  to   = random_pet.server["db"]
}
