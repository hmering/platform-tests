<?xml version="1.0" encoding="UTF-8"?>
<!--
  Pseudo platform: consignee signature (goods delivered) on a data set of this format. Sets the actual delivery
  date (eFTI188, DeliveryTransportEvent/ActualOccurrenceDateTime) to the day of $signatureTime and leaves everything
  else unchanged. The schema of FTI010 allows only format 102 = CCYYMMDD there, so the time of day is not recorded.
-->
<xsl:stylesheet version="3.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:xs="http://www.w3.org/2001/XMLSchema"
                xmlns:rsm="urn:eu:move:eFTI:data:standard:FTI010GetCmdsResponse:1"
                xmlns:ram="urn:eu:move:eFTI:data:standard:ReusableAggregateBusinessInformationEntity:34"
                xmlns:udt="urn:eu:move:eFTI:data:standard:UnqualifiedDataType:34"
                xmlns="urn:eu:move:eFTI:data:standard:ReusableAggregateBusinessInformationEntity:34"
                exclude-result-prefixes="xs">

  <xsl:param name="signatureTime" as="xs:dateTime" required="yes"/>

  <xsl:mode on-no-match="shallow-copy"/>

  <xsl:variable name="actualDeliveryDate" as="element()">
    <ActualOccurrenceDateTime>
      <udt:DateTimeString format="102"><xsl:value-of select="format-dateTime($signatureTime, '[Y0001][M01][D01]')"/></udt:DateTimeString>
    </ActualOccurrenceDateTime>
  </xsl:variable>

  <!-- ActualOccurrenceDateTime is the first element of a transport event -->
  <xsl:template match="/rsm:SpecifiedSupplyChainConsignment/ram:DeliveryTransportEvent">
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:sequence select="$actualDeliveryDate"/>
      <xsl:apply-templates select="node() except ram:ActualOccurrenceDateTime"/>
    </xsl:copy>
  </xsl:template>

  <!-- No delivery event yet: it follows the last of the elements that precede it in the consignment -->
  <xsl:template match="/rsm:SpecifiedSupplyChainConsignment[not(ram:DeliveryTransportEvent)]">
    <xsl:variable name="before" select="ram:CarrierAcceptanceDateTime | ram:GrossWeightMeasure | ram:NetWeightMeasure
        | ram:GrossVolumeMeasure | ram:CODAmount | ram:PackageQuantity | ram:TransportEquipmentQuantity | ram:Information
        | ram:DeclaredValueForCarriageAmount | ram:PaymentArrangementCode | ram:DeliveryInformation
        | ram:CargoInsuranceInstructionsInformation | ram:TransshipmentPermissionIndicator | ram:ConsignorProvidedInformation
        | ram:ContractTermsInformation | ram:ConsignorTradeParty | ram:ConsigneeTradeParty | ram:CarrierTradeParty
        | ram:FreightForwarderTradeParty | ram:ConnectingCarrierTradeParty | ram:CarrierAcceptanceLogisticsLocation
        | ram:TransshipmentLogisticsLocation | ram:ConsigneeReceiptLogisticsLocation | ram:TransportContractReferencedDocument
        | ram:AssociatedReferencedDocument"/>
    <xsl:copy>
      <xsl:apply-templates select="@*"/>
      <xsl:apply-templates select="$before"/>
      <DeliveryTransportEvent>
        <xsl:sequence select="$actualDeliveryDate"/>
      </DeliveryTransportEvent>
      <xsl:apply-templates select="node() except $before"/>
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
