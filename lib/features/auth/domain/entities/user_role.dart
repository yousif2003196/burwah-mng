enum UserRole {
  financialSupervisor,
  merchantSupervisor,
  productSupervisor,
  wasalnySupervisor, // legacy used-goods supervisor (merged into productSupervisor)
  wasalnyRidesSupervisor, // new Wasalny supervisor: وصلني + مشوار المطار (SupervisorForWasalny)
  servicesSupervisor,
  couriersSupervisor, // couriers supervisor (backend SupervisorForDelivery)
  trafficManager, // traffic manager, one per governorate (SupervisorOfGovernorate)
  headOfSupervisors,
  admin, // app owner
}